program test_Ssl;

{ Console test runner for Ssl. The steps in ssl_goldens.inc are commands
  that src/ssl_goldens.py ran in real CPython 3.12 with several versions
  of OpenSSL; RunStep does the same here and compares the answers. A step
  with the answer '?' runs, but the versions do not agree on it. What
  needs two threads, or the state of this computer, follows below.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  StringX, Json, HashLib, PyIO, SocketX, Ssl;

type
  TStep = record
    C, R: string;              { command and answer; C is '' in a title }
  end;
  TCertFile = record
    Name, Text: string;
  end;

  TObjectArray = array of TObject;

{$I ssl_certs.inc}
{$I ssl_goldens.inc}

var
  Passed, Failed, Loose: Integer;
  { the answer so far: what callbacks saw }
  Log: string;
  Names: array of string;
  Objs: TObjectArray;
  TempDir: string;

procedure Check(const What, Got, Want: string);
begin
  if Got = Want then
    Inc(Passed)
  else
  begin
    Inc(Failed);
    WriteLn('FAIL ', What);
    WriteLn('  got:  ', Got);
    WriteLn('  want: ', Want);
  end;
end;

procedure Add(const S: string);
begin
  Log := Log + S + ' ';
end;

{ ---- named objects. Nothing is freed before the end of a script: a
  context must outlive its connections ---- }

var
  Garbage: TObjectArray;

function Find(const Name: string): Integer;
begin
  Result := High(Names);
  while (Result >= 0) and (Names[Result] <> Name) do
    Dec(Result);
end;

procedure Put(const Name: string; Obj: TObject);
var
  I: Integer;
begin
  I := Find(Name);
  if I < 0 then
  begin
    I := Length(Names);
    SetLength(Names, I + 1);
    SetLength(Objs, I + 1);
    Names[I] := Name;
  end
  else if Objs[I] <> nil then
  begin
    SetLength(Garbage, Length(Garbage) + 1);
    Garbage[High(Garbage)] := Objs[I];
  end;
  Objs[I] := Obj;
end;

function Obj(const Name: string): TObject;
var
  I: Integer;
begin
  I := Find(Name);
  if I < 0 then
  begin
    WriteLn('no object ', Name);
    Halt(2);
  end;
  Result := Objs[I];
end;

function Ctx(const Name: string): TSSLContext;
begin
  Result := Obj(Name) as TSSLContext;
end;

function Bio(const Name: string): TMemoryBIO;
begin
  Result := Obj(Name) as TMemoryBIO;
end;

function Sess(const Name: string): TSSLSession;
begin
  if Name = '' then
    Result := nil
  else
    Result := Obj(Name) as TSSLSession;
end;

function Sock(const Name: string): TSSLSocket;
begin
  Result := Obj(Name) as TSSLSocket;
end;

{ contexts go last, sessions before them }
procedure FreeAll;
var
  Pass, I, J: Integer;
  Lists: array[0..1] of TObjectArray;
begin
  Lists[0] := Objs;
  Lists[1] := Garbage;
  for Pass := 0 to 1 do
    for J := 0 to 1 do
      for I := 0 to High(Lists[J]) do
        if (Lists[J][I] <> nil) and
          ((Pass = 1) or not (Lists[J][I] is TSSLContext)) then
          FreeAndNil(Lists[J][I]);
  Names := nil;
  Objs := nil;
  Garbage := nil;
end;

{ ---- how Python shows things ---- }

function Bool(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function OrNone(const S: string): string;
begin
  if S = '' then
    Result := 'None'
  else
    Result := S;
end;

function BytesText(const B: TByteArray): string;
var
  I: Integer;
  Q: Char;
  S: string;
begin
  S := '';
  for I := 0 to High(B) do
    S := S + Chr(B[I]);
  Q := '''';
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"';
  Result := 'b' + Q;
  for I := 1 to Length(S) do
    case S[I] of
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      '\': Result := Result + '\\';
      ' '..'[', ']'..'~':
        if S[I] = Q then
          Result := Result + '\' + Q
        else
          Result := Result + S[I];
    else
      Result := Result + '\x' + LowerCase(HexStr(Ord(S[I]), 2));
    end;
  Result := Result + Q;
end;

function Sha256Hex(const B: TByteArray): string;
var
  H: THashState;
begin
  H := Sha256(B);
  Result := H.HexDigest;
  H.Free;
end;

function Show(const B: TByteArray): string;
begin
  if Length(B) > 64 then
    Result := IntToStr(Length(B)) + ':' + Copy(Sha256Hex(B), 1, 16)
  else
    Result := BytesText(B);
end;

function CipherText(const C: TSSLCipher): string;
begin
  if C.Name = '' then
    Result := 'None'
  else
    Result := Format('(''%s'', ''%s'', %d)', [C.Name, C.Protocol, C.Bits]);
end;

function ErrorText(E: Exception): string;
var
  S: ESSLError;
  P, Q: Integer;
begin
  Result := E.ClassName + ': ' + E.Message;
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message;
  { exceptions of other units, by their Python names }
  if Pos('ECodecs', Result) = 1 then
    Delete(Result, 1, 7);
  if Pos('EBase64Error', Result) = 1 then
    Delete(Result, 1, 7);
  if E is ESSLError then
  begin
    S := ESSLError(E);
    if S.HasErrno then
    begin
      Result := Result + Format(' [%d|%s|%s', [S.Errno, OrNone(S.Library_),
        OrNone(S.Reason)]);
      if E is ESSLCertVerificationError then
        Result := Result + Format('|%d|%s', [S.VerifyCode,
          S.VerifyMessage]);
      Result := Result + ']';
    end
    else
    begin
      { str() of an OSError with one argument }
      Result := S.PyName + ': (' + PythonReprStr(S.Message) + ',) [None|-|-';
      if E is ESSLCertVerificationError then
        Result := Result + '|-|-';
      Result := Result + ']';
    end;
  end;
  { newer versions of OpenSSL have another name for it }
  Result := StringReplace(Result, 'sslv3 alert', 'ssl/tls alert',
    [rfReplaceAll]);
  P := Pos('fd=', Result);
  if P > 0 then
  begin
    Q := P;
    while Result[Q] <> ' ' do
      Inc(Q);
    Delete(Result, P, Q - P + 1);
  end;
end;

{ ---- arguments ---- }

function Num(const S: string; None: Int64 = -9999): Int64;
begin
  if (S = '') or (S = 'None') then
    Result := None
  else if Copy(S, 1, 2) = '0x' then
    Result := StrToInt64('$' + Copy(S, 3, MaxInt))
  else
    Result := StrToInt64(S);
end;

{ the UTF-8 text of a command as Latin-1 bytes }
function Latin(const S: string): TByteArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    if Ord(S[I]) < 128 then
      Result[N] := Ord(S[I])
    else
    begin
      Result[N] := (Ord(S[I]) and 31) shl 6 or (Ord(S[I + 1]) and 63);
      Inc(I);
    end;
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

function Lines(const S: string): string;
begin
  Result := StringReplace(S, '~', #10, [rfReplaceAll]);
end;

function Pattern(N: Integer): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := (I * 7 + I div 256) and 255;
end;

function PurposeOf(const S: string): TPurpose;
begin
  if S = 'server' then
    Result := PurposeServerAuth
  else if S = 'client' then
    Result := PurposeClientAuth
  else
    Result := PurposeFromName('emailProtection');
end;

function ReadFile(const Name: string): string;
var
  F: TFileIO;
  B: TByteArray;
begin
  F := TFileIO.Create(Name);
  try
    B := F.ReadAll;
  finally
    F.Free;
  end;
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

procedure WriteFile(const Name, Text: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Name, fmCreate);
  try
    if Text <> '' then
      F.WriteBuffer(Text[1], Length(Text));
  finally
    F.Free;
  end;
end;

{ the first certificate in a file }
function PemOf(const Name: string): string;
const
  HEAD = '-----BEGIN CERTIFICATE-----';
  FOOT = '-----END CERTIFICATE-----';
begin
  Result := ReadFile(Name);
  Delete(Result, 1, Pos(HEAD, Result) - 1);
  Result := Copy(Result, 1, Pos(FOOT, Result) + Length(FOOT) - 1);
end;

{ ---- the callbacks ---- }

type
  TPassword = class
    Text: string;
    function Ask: RawByteString;
  end;

  TSniMode = class
    Owner: TSSLContext;
    Mode: string;
    function Call(Sender: TObject; const ServerName: string;
      HasName: Boolean; C: TSSLContext): Integer;
  end;

  TMsgMode = class
    Mode: string;
    procedure Call(Sender: TObject; const Direction: string;
      Version, ContentType, MsgType: Integer; const Data: TByteArray);
  end;

function TPassword.Ask: RawByteString;
begin
  Add('asked');
  if Text = 'cb!' then
    raise EPyValueError.Create('no password today');
  Result := Copy(Text, 4, MaxInt);
end;

function TSniMode.Call(Sender: TObject; const ServerName: string;
  HasName: Boolean; C: TSSLContext): Integer;
var
  Name: string;
  Mine: TSSLContext;
begin
  Name := 'None';
  if HasName then
    Name := ServerName;
  if Sender is TSSLSocket then
    Mine := TSSLSocket(Sender).Context
  else
    Mine := (Sender as TSSLObject).Context;
  Add('sni:' + Name + ':' + Bool(C = Owner) + ':' + Bool(Mine = Owner));
  Result := SniOk;
  if Mode = 'raise' then
    raise EPyValueError.Create('sni');
  if Copy(Mode, 1, 6) = 'alert:' then
    Result := StrToInt(Copy(Mode, 7, MaxInt));
  if Copy(Mode, 1, 7) = 'switch:' then
    if Sender is TSSLSocket then
      TSSLSocket(Sender).Context := Ctx(Copy(Mode, 8, MaxInt))
    else
      TSSLObject(Sender).Context := Ctx(Copy(Mode, 8, MaxInt));
end;

procedure TMsgMode.Call(Sender: TObject; const Direction: string;
  Version, ContentType, MsgType: Integer; const Data: TByteArray);
begin
  if Mode = 'raise' then
    raise EPyValueError.Create('msg');
  if (Sender = nil) or (Data = nil) then
    Add('nothing');
  Add(Format('%s:%d:%d:%d', [Direction[1], Version, ContentType, MsgType]));
end;

{ ---- either kind of connection ---- }

function IsObj(const Name: string): Boolean;
begin
  Result := Obj(Name) is TSSLObject;
end;

function Bare(const Name: string): TSSLObject;
begin
  Result := Obj(Name) as TSSLObject;
end;

{ one step of a handshake; True at its end, good or bad }
function HandStep(const Name: string): Boolean;
var
  Side: string;
begin
  Side := Copy(Name, Length(Name), 1);
  try
    if IsObj(Name) then
      Bare(Name).DoHandshake
    else
      Sock(Name).DoHandshake;
    Add(Side + ':done');
    Result := True;
  except
    on E: ESSLWantReadError do
    begin
      Add(Side + ':read');
      Result := False;
    end;
    on E: Exception do
    begin
      Add(Side + ':' + ErrorText(E));
      Result := True;
    end;
  end;
end;

procedure Shake(const Name: string);
var
  I: Integer;
  C, S: Boolean;
begin
  C := False;
  S := False;
  for I := 1 to 6 do
  begin
    C := C or HandStep(Name + '.c');
    S := S or HandStep(Name + '.s');
    if C and S then
      Break;
  end;
end;

function Info(const Name: string): string;
var
  O: TSSLObject;
  S: TSSLSocket;
  Reused: string;
begin
  if IsObj(Name) then
  begin
    O := Bare(Name);
    Result := OrNone(O.Version) + ' ' + CipherText(O.Cipher) + ' ' +
      OrNone(O.SelectedAlpnProtocol) + ' ' + OrNone(O.SelectedNpnProtocol) +
      ' ' + OrNone(O.Compression) + ' ' + IntToStr(O.Pending) + ' ' +
      Bool(O.ServerSide) + ' ' + OrNone(O.ServerHostname) + ' ' +
      Bool(O.SessionReused);
    Exit;
  end;
  S := Sock(Name);
  Reused := Bool(S.SessionReused);
  if S.Conn = nil then
    Reused := 'None';
  Result := OrNone(S.Version) + ' ' + CipherText(S.Cipher) + ' ' +
    OrNone(S.SelectedAlpnProtocol) + ' ' + OrNone(S.SelectedNpnProtocol) +
    ' ' + OrNone(S.Compression) + ' ' + IntToStr(S.Pending) + ' ' +
    Bool(S.ServerSide) + ' ' + OrNone(S.ServerHostname) + ' ' + Reused;
end;

function ReadSome(const Name: string; N: Integer): TByteArray;
begin
  if IsObj(Name) then
    Result := Bare(Name).Read(N)
  else
    Result := Sock(Name).Read(N);
end;

function WriteSome(const Name: string; const Data: TByteArray): string;
begin
  if IsObj(Name) then
    Result := IntToStr(Bare(Name).Write(Data))
  else
    Result := IntToStr(Sock(Name).Write(Data));
end;

function ReadAllOf(const Name: string): string;
var
  All, B: TByteArray;
  N: Integer;
begin
  All := nil;
  try
    while True do
    begin
      B := ReadSome(Name, 100000);
      if B = nil then
      begin
        Add('eof');
        Break;
      end;
      N := Length(All);
      SetLength(All, N + Length(B));
      Move(B[0], All[N], Length(B));
    end;
  except
    on E: Exception do
      Add(ErrorText(E));
  end;
  Result := Show(All);
end;

function Binding(const Name, Kind: string): TByteArray;
begin
  if IsObj(Name) then
    Result := Bare(Name).GetChannelBinding(Kind)
  else
    Result := Sock(Name).GetChannelBinding(Kind);
end;

function Conn(const Name: string): TSSLConnection;
begin
  if IsObj(Name) then
    Result := Bare(Name).Conn
  else
    Result := Sock(Name).Conn;
end;

function ChainText(const Chain: TBytesArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Chain) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(Show(Chain[I]));
  end;
  Result := Result + ']';
end;

{ ---- the commands ---- }

function Attributes(C: TSSLContext): string;
begin
  Result := Format('%d %d %s %d %d %d %s %s %d %s %d %d %s', [C.Protocol,
    C.VerifyMode, Bool(C.CheckHostname), C.Options, C.MinimumVersion,
    C.MaximumVersion, UIntToStr(C.VerifyFlags),
    Bool(C.HostnameChecksCommonName), C.HostFlags,
    Bool(C.PostHandshakeAuth), C.NumTickets, C.SecurityLevel,
    OrNone(C.KeylogFilename)]);
end;

procedure SetAttribute(C: TSSLContext; const Attr, V: string);
begin
  case Attr of
    'verify_mode': C.VerifyMode := Num(V);
    'check_hostname': C.CheckHostname := V <> '0';
    'options': C.Options := Num(V);
    'minimum_version': C.MinimumVersion := Num(V);
    'maximum_version': C.MaximumVersion := Num(V);
    'verify_flags': C.VerifyFlags := UInt64(Num(V));
    'hostname_checks_common_name': C.HostnameChecksCommonName := V <> '0';
    '_host_flags': C.HostFlags := Num(V);
    'post_handshake_auth': C.PostHandshakeAuth := V <> '0';
    'num_tickets': C.NumTickets := Num(V);
    'keylog_filename': C.KeylogFilename := V;
  else
    raise Exception.Create('attribute ' + Attr);
  end;
end;

function CiphersText(C: TSSLContext): string;
var
  X: TSSLCipherInfo;
begin
  Result := '';
  for X in C.GetCiphers do
  begin
    if Result <> '' then
      Result := Result + '; ';
    Result := Result + Format('%d,%s,%s,%s,%d,%d,%s,%s,%s,%s,%s', [X.Id,
      X.Name, X.Protocol, X.Description, X.StrengthBits, X.AlgBits,
      Bool(X.Aead), OrNone(X.Symmetric), OrNone(X.Digest), OrNone(X.Kea),
      OrNone(X.Auth)]);
  end;
end;

function KeylogText(const Name: string): string;
var
  Line: string;
  L: TStringList;
begin
  Result := '';
  L := TStringList.Create;
  try
    L.Text := ReadFile(Name);
    for Line in L do
    begin
      if Result <> '' then
        Result := Result + ' ';
      if Line[1] = '#' then
        Result := Result + Line
      else
        Result := Result + Copy(Line, 1, Pos(' ', Line) - 1);
    end;
  finally
    L.Free;
  end;
end;

function Join(const A: array of string): string;
var
  I: Integer;
begin
  Result := A[0];
  for I := 1 to High(A) do
    Result := Result + ' ' + A[I];
end;

function PurposeText(const P: TPurpose): string;
begin
  Result := Join([IntToStr(P.Nid), P.ShortName, P.LongName, P.Oid]);
end;

{ what the context commands answer; False for another command }
function ContextStep(const V: string; const A: array of string;
  out R: string): Boolean;
var
  C: TSSLContext;
  Der, B: TByteArray;
  Pw: TPassword;
  Sni: TSniMode;
  Msg: TMsgMode;
  S: TSSLSessionStats;
  T: TSSLStoreStats;
  Cert: TSSLCert;
  Name, Text: string;
  N: Integer;
begin
  Result := True;
  R := '';
  case V of
    'ctx': Put(A[0], TSSLContext.Create(Num(A[1])));
    'default':
      begin
        Text := '';
        if A[3] <> '' then
          Text := ReadFile(A[3]);
        Put(A[0], CreateDefaultContext(PurposeOf(A[1]), A[2], '', Text));
      end;
    'unverified':
      Put(A[0], CreateUnverifiedContext(Num(A[1]), Num(A[2]), A[3] = '1',
        PurposeOf(A[4]), A[5], A[6], A[7], '', ''));
    'set': SetAttribute(Ctx(A[0]), A[1], A[2]);
    'get': R := Attributes(Ctx(A[0]));
    'ciphers': Ctx(A[0]).SetCiphers(A[1]);
    'getciphers': R := CiphersText(Ctx(A[0]));
    'alpn':
      if A[1] = '' then
        Ctx(A[0]).SetAlpnProtocols([])
      else
        Ctx(A[0]).SetAlpnProtocols(A[1].Split([',']));
    'npn': Ctx(A[0]).SetNpnProtocols(A[1].Split([',']));
    'ecdh': Ctx(A[0]).SetEcdhCurve(A[1]);
    'dh': Ctx(A[0]).LoadDhParams(A[1]);
    'chain':
      if A[3] = '' then
        Ctx(A[0]).LoadCertChain(A[1], A[2])
      else if A[3] = 'long' then
        Ctx(A[0]).LoadCertChain(A[1], A[2],
          RawByteString(StringOfChar('a', 5000)))
      else if Copy(A[3], 1, 2) = 'cb' then
      begin
        Pw := TPassword.Create;
        try
          Pw.Text := A[3];
          Ctx(A[0]).LoadCertChain(A[1], A[2], @Pw.Ask);
        finally
          Pw.Free;
        end;
      end
      else
        Ctx(A[0]).LoadCertChain(A[1], A[2],
          RawByteString(Copy(A[3], 2, MaxInt)));
    'verify':
      begin
        Text := '';
        if A[3] <> '' then
          Text := ReadFile(A[3]);
        Ctx(A[0]).LoadVerifyLocations(A[1], A[2], Text);
      end;
    'cadata': Ctx(A[0]).LoadVerifyLocations('', '', Lines(A[1]));
    'cader':
      begin
        Der := nil;
        for Name in A[1].Split([',']) do
          if Name <> '' then
          begin
            B := PemCertToDerCert(PemOf(Name));
            N := Length(Der);
            SetLength(Der, N + Length(B));
            Move(B[0], Der[N], Length(B));
          end;
        for N := 1 to Length(A[2]) do
        begin
          SetLength(Der, Length(Der) + 1);
          Der[High(Der)] := Ord(A[2][N]);
        end;
        Ctx(A[0]).LoadVerifyData(Der);
      end;
    'stats':
      begin
        T := Ctx(A[0]).CertStoreStats;
        R := Format('%d %d %d', [T.X509, T.Crl, T.X509Ca]);
      end;
    'sstats':
      begin
        S := Ctx(A[0]).SessionStats;
        R := Format('%d %d %d %d %d %d %d %d %d %d %d', [S.Number,
          S.Connect, S.ConnectGood, S.ConnectRenegotiate, S.Accept,
          S.AcceptGood, S.AcceptRenegotiate, S.Hits, S.Misses, S.Timeouts,
          S.CacheFull]);
      end;
    'cacerts':
      for Cert in Ctx(A[0]).GetCaCerts do
      begin
        if R <> '' then
          R := R + '; ';
        R := R + CertRepr(Cert);
      end;
    'cacertsder':
      for B in Ctx(A[0]).GetCaCertsDer do
      begin
        if R <> '' then
          R := R + '; ';
        R := R + Show(B);
      end;
    'sni':
      begin
        C := Ctx(A[0]);
        if A[1] = 'none' then
          C.SniCallback := nil
        else
        begin
          Sni := TSniMode.Create;
          Put('sni mode', Sni);
          Sni.Owner := C;
          Sni.Mode := A[1];
          if A[1] = 'shim' then
            C.SetServernameCallback(@Sni.Call)
          else
            C.SniCallback := @Sni.Call;
        end;
      end;
    'msg':
      if A[1] = 'none' then
        Ctx(A[0]).MsgCallback := nil
      else
      begin
        Msg := TMsgMode.Create;
        Put('msg mode', Msg);
        Msg.Mode := A[1];
        Ctx(A[0]).MsgCallback := @Msg.Call;
      end;
    'keylog': R := KeylogText(A[0]);
  else
    Result := False;
  end;
end;

function ConnectionStep(const V: string; const A: array of string;
  out R: string): Boolean;
var
  CS, SC: TMemoryBIO;
  B, D: TByteArray;
  List: TSSLCiphers;
  X: TSSLSession;
  I: Integer;
  Cert: TSSLCert;
begin
  Result := True;
  R := '';
  case V of
    'bio': Put(A[0], TMemoryBIO.Create);
    'bwrite': R := IntToStr(Bio(A[0]).Write(Latin(A[1])));
    'bread': R := Show(Bio(A[0]).Read(Num(A[1], -1)));
    'bstat': R := IntToStr(Bio(A[0]).Pending) + ' ' + Bool(Bio(A[0]).Eof);
    'beof': Bio(A[0]).WriteEof;
    'pair':
      begin
        CS := TMemoryBIO.Create;
        SC := TMemoryBIO.Create;
        Put(A[0] + '.cs', CS);
        Put(A[0] + '.sc', SC);
        Put(A[0] + '.c', Ctx(A[1]).WrapBio(SC, CS, False, A[3],
          Sess(A[4])));
        Put(A[0] + '.s', Ctx(A[2]).WrapBio(CS, SC, True));
      end;
    'wrapbio':
      begin
        CS := TMemoryBIO.Create;
        SC := TMemoryBIO.Create;
        Put('bio 1', CS);
        Put('bio 2', SC);
        Put(A[0], Ctx(A[1]).WrapBio(CS, SC, A[2] = '1', A[3], Sess(A[4])));
      end;
    'shake': Shake(A[0]);
    'hs':
      if IsObj(A[0]) then
        Bare(A[0]).DoHandshake
      else
        Sock(A[0]).DoHandshake(A[1] = '1');
    'w': R := WriteSome(A[0], Latin(A[1]));
    'wn': R := WriteSome(A[0], Pattern(Num(A[1])));
    'r': R := Show(ReadSome(A[0], Num(A[1])));
    'rall': R := ReadAllOf(A[0]);
    'pend':
      if IsObj(A[0]) then
        R := IntToStr(Bare(A[0]).Pending)
      else
        R := IntToStr(Sock(A[0]).Pending);
    'unwrap':
      if IsObj(A[0]) then
      begin
        Bare(A[0]).Unwrap;
        R := 'None';
      end
      else
        R := Bool(Sock(A[0]).Unwrap = Obj(A[0]));
    'pha':
      if IsObj(A[0]) then
        Bare(A[0]).VerifyClientPostHandshake
      else
        Sock(A[0]).VerifyClientPostHandshake;
    'info': R := Info(A[0]);
    'shared':
      begin
        if IsObj(A[0]) then
          Result := Bare(A[0]).SharedCiphers(List)
        else
          Result := Sock(A[0]).SharedCiphers(List);
        if not Result then
          R := 'None'
        else
        begin
          for I := 0 to High(List) do
          begin
            if I > 0 then
              R := R + ', ';
            R := R + CipherText(List[I]);
          end;
          R := '[' + R + ']';
        end;
        Result := True;
      end;
    'cert':
      begin
        if IsObj(A[0]) then
          Cert := Bare(A[0]).GetPeerCert
        else
          Cert := Sock(A[0]).GetPeerCert;
        R := CertRepr(Cert);
      end;
    'der':
      begin
        if IsObj(A[0]) then
          B := Bare(A[0]).GetPeerCertDer
        else
          B := Sock(A[0]).GetPeerCertDer;
        if B = nil then
          R := 'None'
        else
          R := Show(B);
      end;
    'chains':
      R := ChainText(Conn(A[0]).GetVerifiedChain) + ' ' +
        ChainText(Conn(A[0]).GetUnverifiedChain);
    'bind':
      begin
        if A[1] = '' then
          B := Binding(A[0], 'tls-unique')
        else
          B := Binding(A[0], A[1]);
        if B = nil then
          R := 'None'
        else
          R := IntToStr(Length(B));
      end;
    'bindeq':
      begin
        B := Binding(A[0] + '.c', 'tls-unique');
        D := Binding(A[0] + '.s', 'tls-unique');
        R := Bool(BytesText(B) = BytesText(D));
      end;
    'sess':
      begin
        if IsObj(A[1]) then
          X := Bare(A[1]).GetSession
        else
          X := Sock(A[1]).GetSession;
        Put(A[0], X);
        R := 'got';
        if X = nil then
          R := 'None';
      end;
    'sinfo':
      begin
        X := Sess(A[0]);
        R := Format('%s %d %d %d', [Bool(X.HasTicket), X.Timeout,
          X.TicketLifetimeHint, Length(X.Id)]);
      end;
    'setsess':
      if IsObj(A[0]) then
        Bare(A[0]).SetSession(Sess(A[1]))
      else
        Sock(A[0]).SetSession(Sess(A[1]));
    'sesseq': R := Bool(Sess(A[0]).Equals(Sess(A[1])));
    'setctx':
      if IsObj(A[0]) then
        Bare(A[0]).Context := Ctx(A[1])
      else
        Sock(A[0]).Context := Ctx(A[1]);
    'isctx':
      if IsObj(A[0]) then
        R := Bool(Bare(A[0]).Context = Ctx(A[1]))
      else
        R := Bool(Sock(A[0]).Context = Ctx(A[1]));
  else
    Result := False;
  end;
end;

function ReprText(S: TSSLSocket): string;
var
  P, Q: Integer;
begin
  Result := S.Repr;
  P := Pos('fd=', Result);
  Q := P;
  while Result[Q] <> ' ' do
    Inc(Q);
  Delete(Result, P, Q - P + 1);
  P := Pos(', laddr', Result);
  if P > 0 then
    Result := Copy(Result, 1, P - 1);
end;

procedure WrapNew(const A: array of string);
var
  S: TPySocket;
begin
  if A[6] = 'dgram' then
    S := TPySocket.Create(AF_INET, SOCK_DGRAM)
  else
    S := TPySocket.Create(AF_INET, SOCK_STREAM);
  try
    Put(A[0], Ctx(A[1]).WrapSocket(S, A[2] = '1', A[3], A[4] <> '0',
      A[5] <> '0', Sess(A[7])));
  finally
    S.Free;
  end;
end;

function SocketStep(const V: string; const A: array of string;
  out R: string): Boolean;
var
  X, Y: TPySocket;
  S: TSSLSocket;
  Addr: TSockAddress;
  B: TByteArray;
  N: Int64;
  F: TFileIO;
  W: TBinaryIOBase;
  T: TTextIOWrapper;
begin
  Result := True;
  R := '';
  case V of
    'spair':
      begin
        SocketPair(X, Y);
        X.SetTimeout(5);
        Y.SetTimeout(5);
        try
          Put(A[0] + '.c', Ctx(A[1]).WrapSocket(X, False, A[3], False, True,
            Sess(A[4])));
          Put(A[0] + '.s', Ctx(A[2]).WrapSocket(Y, True, '', False));
          R := IntToStr(X.Fileno) + ' ' + IntToStr(Y.Fileno);
        finally
          X.Free;
          Y.Free;
        end;
      end;
    'wrap': WrapNew(A);
    'nonblock':
      begin
        SocketPair(X, Y);
        X.SetBlocking(False);
        try
          Ctx(A[0]).WrapSocket(X, False, 'localhost').Free;
        finally
          X.Free;
          Y.Free;
        end;
      end;
    'listen':
      begin
        Sock(A[0]).Bind(InetAddr('127.0.0.1', 0));
        Sock(A[0]).Listen;
      end;
    'conn':
      begin
        Addr := Sock(A[1]).GetSockName;
        if A[2] = '1' then
          R := IntToStr(Sock(A[0]).ConnectEx(Addr))
        else
          Sock(A[0]).Connect(Addr);
      end;
    'refused':
      begin
        X := TPySocket.Create;
        X.Bind(InetAddr('127.0.0.1', 0));
        Addr := X.GetSockName;
        X.Free;
        if A[1] = '1' then
          R := Bool(Sock(A[0]).ConnectEx(Addr) <> 0)
        else
          try
            Sock(A[0]).Connect(Addr);
          except
            on E: EPyOSError do
              R := E.PyName;
          end;
      end;
    'accept':
      begin
        X := Sock(A[1]).Accept(Addr);
        Put(A[0], X);
        R := Addr.Host;
      end;
    'time':
      if A[1] = 'None' then
        Sock(A[0]).SetTimeout(TimeoutNone)
      else
        Sock(A[0]).SetTimeout(StrToFloat(A[1], DefaultFormatSettings));
    'gettime': R := PythonFloatRepr(Sock(A[0]).GetTimeout);
    'recv': R := Show(Sock(A[0]).Recv(Num(A[1]), Num(A[2], 0)));
    'recvinto':
      begin
        B := nil;
        SetLength(B, Num(A[1]));
        N := Sock(A[0]).RecvInto(B, Num(A[2], 0), Num(A[3], 0));
        R := IntToStr(N) + ' ' + Show(B);
      end;
    'recvfrom': Sock(A[0]).RecvFrom(10, Addr);
    'recvfrominto':
      begin
        B := nil;
        SetLength(B, 10);
        Sock(A[0]).RecvFromInto(B, Addr);
      end;
    'send': R := IntToStr(Sock(A[0]).Send(Latin(A[1]), Num(A[2], 0)));
    'sendall': Sock(A[0]).SendAll(Latin(A[1]), Num(A[2], 0));
    'sendalln': Sock(A[0]).SendAll(Pattern(Num(A[1])));
    'sendto': Sock(A[0]).SendTo(Latin('x'), InetAddr('127.0.0.1', 9));
    'dup': Sock(A[0]).Dup;
    'shutdown': Sock(A[0]).Shutdown(Num(A[1]));
    'close': Sock(A[0]).Close;
    'detach':
      begin
        N := Sock(A[0]).Detach;
        R := Bool(N >= 0);
        CloseSocketFd(N);
      end;
    'repr': R := ReprText(Sock(A[0]));
    'flags':
      begin
        S := Sock(A[0]);
        R := Join([Bool(S.ServerSide), OrNone(S.ServerHostname),
          Bool(S.DoHandshakeOnConnect), Bool(S.SuppressRaggedEofs),
          Bool(S.Conn = nil)]);
      end;
    'lines':
      begin
        T := Sock(A[0]).MakeText('r', 'ascii');
        try
          R := '[' + PythonReprStr(T.ReadLine);
          R := R + ', ' + PythonReprStr(T.ReadLine) + ']';
        finally
          T.Free;
        end;
      end;
    'mkwrite':
      begin
        W := Sock(A[0]).MakeBinary('wb');
        try
          B := Latin(A[1]);
          R := IntToStr(W.Write(B));
        finally
          W.Free;
        end;
      end;
    'sendfile':
      begin
        F := TFileIO.Create(A[1]);
        try
          N := Sock(A[0]).SendFile(F, Num(A[2], 0), Num(A[3], CountNone));
          R := IntToStr(N) + ' ' + IntToStr(F.Tell);
        finally
          F.Free;
        end;
      end;
    'plain':
      begin
        { a second object on the descriptor }
        X := FromFd(Sock(A[0]).Fileno, Sock(A[0]).Family, SOCK_STREAM);
        X.SendAllStr('GET / HTTP/1.0'#13#10#13#10);
        X.Free;
      end;
  else
    Result := False;
  end;
end;

function Env(const Name, Value: string): Boolean; forward;

function ModuleStep(const V: string; const A: array of string;
  out R: string): Boolean;
var
  B, D: TByteArray;
  P: TDefaultVerifyPaths;
begin
  Result := True;
  R := '';
  case V of
    'decode': R := CertRepr(DecodeCertFile(A[0]));
    'pem':
      begin
        B := PemCertToDerCert(PemOf(A[0]));
        R := Show(B) + ' ' + Bool(DerCertToPemCert(B) = PemOf(A[0]) + #10);
      end;
    'topem': R := PythonReprStr(DerCertToPemCert(Latin(A[0])));
    'toder': R := Show(PemCertToDerCert(Lines(A[0])));
    'certtime': R := IntToStr(CertTimeToSeconds(A[0]));
    'dns': R := Bool(DnsnameMatch(A[0], A[1]));
    'ip':
      begin
        D := InetPaton(A[1]);
        R := Bool(IpaddressMatch(Lines(A[0]), D));
      end;
    'oid': R := PurposeText(PurposeFromOid(A[0]));
    'name': R := PurposeText(PurposeFromName(A[0]));
    'nid': R := PurposeText(PurposeFromNid(Num(A[0])));
    'protoname': R := GetProtocolName(Num(A[0]));
    'rand': R := IntToStr(Length(RandBytes(Num(A[0]))));
    'env': Env(A[0], A[1]);
    'paths':
      begin
        P := GetDefaultVerifyPaths;
        R := Join([OrNone(P.Cafile), OrNone(P.Capath), P.OpensslCafileEnv,
          P.OpensslCapathEnv]);
      end;
  else
    Result := False;
  end;
end;

{$IFDEF UNIX}
function c_setenv(Name, Value: PChar; Over: LongInt): LongInt; cdecl;
  external 'c' name 'setenv';
function c_unsetenv(Name: PChar): LongInt; cdecl; external 'c'
  name 'unsetenv';

{ OpenSSL asks the C library, which may have moved the table since the
  program started }
var
  c_environ: PPChar; external name 'environ';

function Env(const Name, Value: string): Boolean;
begin
  if Value = 'unset' then
    Result := c_unsetenv(PChar(Name)) = 0
  else
    Result := c_setenv(PChar(Name), PChar(Value), 1) = 0;
  envp := c_environ;
end;
{$ELSE}
function SetEnvironmentVariableA(Name, Value: PChar): LongBool; stdcall;
  external 'kernel32.dll';

function Env(const Name, Value: string): Boolean;
begin
  if Value = 'unset' then
    Result := SetEnvironmentVariableA(PChar(Name), nil)
  else
    Result := SetEnvironmentVariableA(PChar(Name), PChar(Value));
end;
{$ENDIF}

{ True where Windows cannot give the recorded answer: the texts and
  numbers of socket errors, Unix sockets, a long of 64 bits, fopen('')
  (EINVAL there), and a read after writing to a peer that is gone (the
  connection is aborted there) }
function OnlyUnix(const Step: TStep): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := ((Pos('[Errno', Step.R) > 0) and
    (Pos('[Errno 2]', Step.R) = 0)) or (Pos('repr|', Step.C) = 1) or
    (Pos('laddr', Step.R) > 0) or (Pos('18446744073709551615', Step.R) > 0) or
    (Pos(' 4294967296 ', Step.R) > 0) or (Step.C = 'chain|c|') or
    (Step.C = 'recv|p.c|5');
  {$ELSE}
  Result := Step.C = '';
  {$ENDIF}
end;

procedure RunStep(const Title: string; const Step: TStep);
var
  Parts: TStringArray;
  A: array[0..9] of string;
  I: Integer;
  R, Verb: string;
begin
  Log := '';
  Parts := Step.C.Split(['|']);
  Verb := Parts[0];
  for I := 0 to High(A) do
    if I + 1 <= High(Parts) then
      A[I] := Parts[I + 1]
    else
      A[I] := '';
  try
    if not ContextStep(Verb, A, R) and not ConnectionStep(Verb, A, R) and
      not SocketStep(Verb, A, R) and not ModuleStep(Verb, A, R) then
    begin
      WriteLn('no command ', Verb);
      Halt(2);
    end;
  except
    on E: Exception do
      R := ErrorText(E);
  end;
  if R = '' then
    R := 'ok';
  if (Step.R = '?') or (Step.R = '-') or OnlyUnix(Step) then
    Inc(Loose)
  else
    Check(Title + ': ' + Step.C, Log + R, Step.R);
end;

procedure RunSteps;
var
  I: Integer;
  Title: string;
begin
  Title := '';
  for I := 0 to High(STEPS) do
    if STEPS[I].C = '' then
    begin
      FreeAll;
      Title := STEPS[I].R;
    end
    else
      RunStep(Title, STEPS[I]);
  FreeAll;
end;

{ ---- what needs a server in a thread ---- }

type
  { accepts one connection and echoes it in upper case }
  TEchoServer = class(TThread)
    Listener: TPySocket;
    Context: TSSLContext;
    { what went wrong, and what was read }
    Trouble, Seen: string;
    Port: Integer;
    constructor Create(C: TSSLContext);
    destructor Destroy; override;
    procedure Execute; override;
  end;

  { blocks in a read until the main thread closes the socket }
  TReader = class(TThread)
    Tls: TSSLSocket;
    Answer: string;
    procedure Execute; override;
  end;

constructor TEchoServer.Create(C: TSSLContext);
begin
  Context := C;
  Listener := CreateServer(InetAddr('127.0.0.1', 0));
  Port := Listener.GetSockName.Port;
  inherited Create(False);
end;

destructor TEchoServer.Destroy;
begin
  WaitFor;
  Listener.Free;
  inherited Destroy;
end;

procedure TEchoServer.Execute;
var
  Plain: TPySocket;
  Tls: TSSLSocket;
  B: TByteArray;
  I: Integer;
begin
  Plain := nil;
  Tls := nil;
  try
    Plain := Listener.Accept;
    Plain.SetTimeout(20);
    Tls := Context.WrapSocket(Plain, True);
    while True do
    begin
      B := Tls.Recv(1000);
      if B = nil then
        Break;
      Seen := Seen + BytesText(B);
      for I := 0 to High(B) do
        B[I] := Ord(UpCase(Chr(B[I])));
      Tls.SendAll(B);
    end;
    Tls.Unwrap;
  except
    on E: Exception do
      Trouble := ErrorText(E);
  end;
  Tls.Free;
  Plain.Free;
end;

procedure TReader.Execute;
begin
  try
    Answer := Show(Tls.Recv(10));
  except
    on E: Exception do
      Answer := ErrorText(E);
  end;
end;

procedure RunThreads;
var
  Server, Client: TSSLContext;
  Echo: TEchoServer;
  Plain, Other: TPySocket;
  Tls: TSSLSocket;
  Text: TTextIOWrapper;
  Reader: TReader;
  InBio: TMemoryBIO;
  Got, Pem: string;
begin
  Server := TSSLContext.Create(PROTOCOL_TLS_SERVER);
  Server.LoadCertChain('keycert3.pem');
  Client := CreateDefaultContext(PurposeServerAuth, 'pycacert.pem');

  { handshakes on connect, on both sides }
  Echo := TEchoServer.Create(Server);
  Plain := CreateConnection('127.0.0.1', Echo.Port, 20);
  Tls := Client.WrapSocket(Plain, False, 'localhost');
  Check('detached', IntToStr(Plain.Fileno), '-1');
  Plain.Free;
  Check('timeout kept', IntToStr(Round(Tls.GetTimeout)), '20');
  Tls.SendAllStr('hello');
  Check('echo', Tls.RecvStr(100), 'HELLO');
  Text := Tls.MakeText('rw', 'ascii', '', '');
  Text.Write('through a file'#10);
  Text.Flush;
  Check('echo in a file', Text.ReadLine, 'THROUGH A FILE'#10);
  Text.Free;
  Check('unwrap', Bool(Tls.Unwrap = Tls), 'True');
  Check('unwrapped', Bool(Tls.Conn = nil), 'True');
  Tls.Free;
  Echo.WaitFor;
  Check('server saw', Echo.Seen, 'b''hello''b''through a file\n''');
  Check('server trouble', Echo.Trouble, '');
  Echo.Free;

  { connect() of a wrapped socket }
  Echo := TEchoServer.Create(Server);
  Plain := TPySocket.Create;
  Plain.SetTimeout(20);
  Tls := Client.WrapSocket(Plain, False, 'localhost');
  Plain.Free;
  Tls.Connect(InetAddr('127.0.0.1', Echo.Port));
  Tls.SendAllStr('x');
  Check('connect', Tls.RecvStr(10) + ' ' + Tls.Version, 'X TLSv1.3');
  Tls.Unwrap;
  Tls.Free;
  Echo.Free;

  { get_server_certificate }
  Echo := TEchoServer.Create(Server);
  Pem := GetServerCertificate('127.0.0.1', Echo.Port);
  Check('get_server_certificate', Pem, PemOf('keycert3.pem') + #10);
  Echo.Free;
  Echo := TEchoServer.Create(Server);
  Pem := GetServerCertificate('127.0.0.1', Echo.Port, PROTOCOL_TLS_CLIENT,
    'pycacert.pem', 20);
  Check('get_server_certificate(ca_certs)', Pem,
    PemOf('keycert3.pem') + #10);
  Echo.Free;
  Echo := TEchoServer.Create(Server);
  try
    Got := GetServerCertificate('127.0.0.1', Echo.Port, PROTOCOL_TLS_CLIENT,
      'keycert.pem');
  except
    on E: Exception do
      Got := ErrorText(E);
  end;
  Check('get_server_certificate of a stranger', Got,
    'SSLCertVerificationError: [SSL: CERTIFICATE_VERIFY_FAILED] ' +
    'certificate verify failed: unable to get local issuer certificate ' +
    '(_ssl.c:1000) [1|SSL|CERTIFICATE_VERIFY_FAILED|20|unable to get ' +
    'local issuer certificate]');
  Echo.WaitFor;
  { on Windows a reset may overtake the alert }
  if Pos('ConnectionResetError', Echo.Trouble) <> 1 then
    Check('the server hears of it', Echo.Trouble,
      'SSLError: [SSL: TLSV1_ALERT_UNKNOWN_CA] tlsv1 alert unknown ca ' +
      '(_ssl.c:1000) [1|SSL|TLSV1_ALERT_UNKNOWN_CA]');
  Echo.Free;

  { one thread may shut a socket down under another's read }
  SocketPair(Plain, Other);
  Tls := Client.WrapSocket(Plain, False, 'localhost', False);
  Plain.Free;
  Reader := TReader.Create(True);
  Reader.Tls := Tls;
  Reader.Start;
  Sleep(100);
  Tls.Shutdown(SHUT_RDWR);
  { on Windows that does not wake a read, but this does }
  Other.Close;
  Reader.WaitFor;
  Check('shutdown under a read', Bool(Reader.Answer <> ''), 'True');
  Reader.Free;
  Tls.Free;
  Other.Free;

  { SSLObject._create of the head of the branch; 3.12.3 has no checks }
  InBio := TMemoryBIO.Create;
  Got := '';
  try
    Server.WrapBio(InBio, InBio, True, 'localhost');
  except
    on E: Exception do
      Got := ErrorText(E);
  end;
  Check('server_hostname of a server', Got,
    'ValueError: server_hostname can only be specified in client mode');
  { bits above 32 are kept }
  Server.Options := Int64(1) shl 40;
  Check('64 bits of options', IntToStr(Server.Options), '1099511627776');
  InBio.Free;

  Client.Free;
  Server.Free;

  { the library }
  Check('version number', Bool(OpenSSLVersionNumber >= $10101000), 'True');
  Check('version info', IntToStr(OpenSSLVersionInfo[0]),
    IntToStr(OpenSSLVersionNumber shr 28));
  Check('version text', Copy(OpenSSLVersion, 1, 8), 'OpenSSL ');
  Check('rand status', Bool(RandStatus), 'True');
  RandAdd(Latin('some entropy'), 75.0);
  Client := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
  Client.LoadDefaultCerts;
  Client.LoadDefaultCerts(PurposeClientAuth);
  Check('default certificates', Bool(Client.CertStoreStats.X509 >= 0),
    'True');
  Client.Free;
  {$IFDEF WINDOWS}
  Check('Windows stores', Bool(Length(EnumCertificates('ROOT')) > 0) + ' ' +
    Bool(EnumCertificates('ROOT')[0].Encoding = 'x509_asn'), 'True True');
  Check('Windows revocation lists', Bool(Length(EnumCrls('CA')) >= 0),
    'True');
  {$ENDIF}
end;

procedure MakeFiles;
var
  I: Integer;
begin
  I := 0;
  repeat
    Inc(I);
    TempDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
      Format('test_ssl_%d_%d', [GetProcessID, I]);
    if I > 100 then
    begin
      WriteLn('cannot make ', TempDir);
      Halt(2);
    end;
  until CreateDir(TempDir);
  ChDir(TempDir);
  for I := 0 to High(CERT_FILES) do
    WriteFile(CERT_FILES[I].Name, CERT_FILES[I].Text);
end;

procedure DropFiles;
var
  Found: TSearchRec;
begin
  if FindFirst('*', faAnyFile, Found) = 0 then
  begin
    repeat
      if Found.Attr and faDirectory = 0 then
        DeleteFile(Found.Name);
    until FindNext(Found) <> 0;
    FindClose(Found);
  end;
  ChDir('..');
  RemoveDir(TempDir);
end;

begin
  DefaultFormatSettings.DecimalSeparator := '.';
  if not SslAvailable then
  begin
    WriteLn('OpenSSL is not here');
    Halt(1);
  end;
  WriteLn(OpenSSLVersion);
  MakeFiles;
  try
    RunSteps;
    RunThreads;
  finally
    DropFiles;
  end;
  WriteLn('passed: ', Passed, ' failed: ', Failed, ' not compared: ',
    Loose);
  if Failed > 0 then
    Halt(1);
end.
