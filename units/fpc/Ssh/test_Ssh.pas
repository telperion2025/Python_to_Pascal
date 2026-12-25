program test_Ssh;

{ Console test runner for SshKeys, Ssh and Sftp.
  Keys, fingerprints and signatures are recorded from ssh-keygen and
  paramiko by src/ssh_goldens.py. The connections are between the client and
  the server of this library over the loopback, with a small SFTP server over
  files in memory. Both sides were also tried against others: "test_Ssh serve
  PORT" runs the server of this test for ssh, sftp and paramiko.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, TestKit, SocketX, Base64X,
  Cryptography, SshKeys, Ssh, Sftp;

{$I ssh_goldens.inc}

type
  TMemoryFile = record
    Path, Data: string;
    IsDir: Boolean;
    Mode, Time: LongWord;
  end;

  { user 'andy' with the password 'secret', or with UserKey }
  TTestServer = class(TSshServer)
  private
    FFiles: array of TMemoryFile;
    function Find(const Path: string): Integer;
    procedure Put(const Path: string; IsDir: Boolean);
    procedure ServeSftp(Channel: TSshChannel);
  public
    UserKey: TSshKey;
    ErrorLock: TRTLCriticalSection;
    Errors: string;               { all of them, one on each line }
    constructor Create;
    destructor Destroy; override;
    function CheckNone(const User: string): Boolean; override;
    function CheckPassword(const User, Password: string): Boolean; override;
    function CheckPublicKey(const User: string; Key: TSshKey): Boolean;
      override;
    function Exec(Channel: TSshChannel; const Command: string): Integer;
      override;
    function Shell(Channel: TSshChannel): Integer; override;
    function HasSubsystem(const Name: string): Boolean; override;
    function Subsystem(Channel: TSshChannel; const Name: string): Integer;
      override;
    procedure ConnectionError(E: Exception); override;
    { waits for an error: it is reported just after the connection is closed,
      and errors of earlier connections may come in between }
    function HadError(const Text: string): Boolean;
  end;

var
  F: TStringArray;
  Row: string;
  Server: TTestServer;
  Port: Integer;

{ ---- Server ---- }

constructor TTestServer.Create;
begin
  inherited Create;
  InitCriticalSection(ErrorLock);
  Put('/', True);
end;

destructor TTestServer.Destroy;
begin
  { no connection may use the key any more }
  Stop;
  UserKey.Free;
  DoneCriticalSection(ErrorLock);
  inherited Destroy;
end;

procedure TTestServer.ConnectionError(E: Exception);
begin
  EnterCriticalSection(ErrorLock);
  Errors := Errors + E.Message + #10;
  LeaveCriticalSection(ErrorLock);
end;

function TTestServer.HadError(const Text: string): Boolean;
var
  Tries: Integer;
begin
  for Tries := 1 to 500 do
  begin
    EnterCriticalSection(ErrorLock);
    Result := Pos(#10 + Text + #10, #10 + Errors) > 0;
    LeaveCriticalSection(ErrorLock);
    if Result then
      Exit;
    Sleep(10);
  end;
end;

function TTestServer.CheckNone(const User: string): Boolean;
begin
  Result := User = 'nobody';
end;

function TTestServer.CheckPassword(const User, Password: string): Boolean;
begin
  Result := (User = 'andy') and (Password = 'secret');
end;

function TTestServer.CheckPublicKey(const User: string; Key: TSshKey):
  Boolean;
begin
  Result := (User = 'andy') and Key.SameAs(UserKey);
end;

function TTestServer.Exec(Channel: TSshChannel; const Command: string):
  Integer;
var
  Part: string;
begin
  Result := 0;
  case Command of
    'cat':
      repeat
        Part := Channel.Recv(100000);
        Channel.SendAll(Part);
      until Part = '';
    'fail':
      begin
        Channel.SendAll('out');
        Channel.SendStderr('err');
        Result := 3;
      end;
    'env': Channel.SendAll(Channel.Environment('LANG'));
    'wait': Channel.ReadAll;
    'much': Channel.SendAll(StringOfChar('m', 5000000));
  else
    Channel.SendAll(Channel.Transport.User + ' says ' + Command);
  end;
end;

{ like a router: a prompt, and an echo of what is typed }
function TTestServer.Shell(Channel: TSshChannel): Integer;
var
  Line, Part: string;
  I: Integer;
begin
  Channel.SendAll(Format('%s %dx%d'#13#10'router#', [Channel.Term,
    Channel.Columns, Channel.Rows]));
  Line := '';
  repeat
    I := Pos(#10, Line);
    if I = 0 then
    begin
      Part := Channel.Recv(1000);
      if Part = '' then
        Exit(1);
      Channel.SendAll(Part);
      Line := Line + Part;
      Continue;
    end;
    Part := Copy(Line, 1, I - 1);
    System.Delete(Line, 1, I);
    if Part = 'exit' then
      Exit(0);
    Channel.SendAll('you typed ' + Part + #13#10'router#');
  until False;
end;

function TTestServer.HasSubsystem(const Name: string): Boolean;
begin
  Result := Name = 'sftp';
end;

function TTestServer.Subsystem(Channel: TSshChannel; const Name: string):
  Integer;
begin
  ServeSftp(Channel);
  Result := 0;
end;

function TTestServer.Find(const Path: string): Integer;
begin
  for Result := 0 to High(FFiles) do
    if FFiles[Result].Path = Path then
      Exit;
  Result := -1;
end;

procedure TTestServer.Put(const Path: string; IsDir: Boolean);
var
  N: Integer;
begin
  N := Length(FFiles);
  SetLength(FFiles, N + 1);
  FFiles[N].Path := Path;
  FFiles[N].IsDir := IsDir;
  FFiles[N].Mode := &100644;
  if IsDir then
    FFiles[N].Mode := &40755;
  FFiles[N].Time := 1000;
end;

{ handles are the paths, with the position of a listing behind a folder }
procedure TTestServer.ServeSftp(Channel: TSshChannel);
var
  Buffer, Part, Path, Fields, Listed: string;
  R: TSshReader;
  Kind: Byte;
  Id, Len, Flags: LongWord;
  I, J, Count: Integer;
  Offset: Int64;

  procedure Send(AKind: Byte; const Data: string);
  begin
    Channel.SendAll(SshKeys.PutUInt32(Length(Data) + 5) + Chr(AKind) +
      SshKeys.PutUInt32(Id) + Data);
  end;

  procedure Status(Code: LongWord; const Text: string);
  begin
    Send(101, SshKeys.PutUInt32(Code) + SshKeys.PutString(Text) +
      SshKeys.PutString(''));
  end;

  function Attributes(N: Integer): string;
  begin
    Result := SshKeys.PutUInt32(1 or 4 or 8) +
      SshKeys.PutUInt64(Length(FFiles[N].Data)) +
      SshKeys.PutUInt32(FFiles[N].Mode) + SshKeys.PutUInt32(FFiles[N].Time) +
      SshKeys.PutUInt32(FFiles[N].Time);
  end;

  function ReadPath: string;
  begin
    Result := R.ReadString;
    if (Result = '.') or (Result = '') then
      Result := '/';
    if Result[1] <> '/' then
      Result := '/' + Result;
    if (Length(Result) > 1) and (Copy(Result, Length(Result) - 1, 2) = '/.')
      then
      SetLength(Result, Length(Result) - 1);
    if (Length(Result) > 1) and (Result[Length(Result)] = '/') then
      SetLength(Result, Length(Result) - 1);
  end;

begin
  Buffer := '';
  Listed := '';
  repeat
    Part := Channel.Recv(1000000);
    if Part = '' then
      Exit;
    Buffer := Buffer + Part;
    repeat
      if Length(Buffer) < 4 then
        Break;
      R := SshKeys.NewSshReader(Buffer);
      Len := R.ReadUInt32;
      if Length(Buffer) < 4 + Len then
        Break;
      R := SshKeys.NewSshReader(R.ReadBytes(Len));
      System.Delete(Buffer, 1, 4 + Len);
      Kind := R.ReadByte;
      Id := R.ReadUInt32;
      if Kind = 1 then
      begin
        Channel.SendAll(SshKeys.PutUInt32(5) + #2 + SshKeys.PutUInt32(3));
        Continue;
      end;
      Path := ReadPath;
      I := Find(Path);
      if (I < 0) and not (Kind in [3, 14, 16]) then
      begin
        Status(2, 'No such file');
        Continue;
      end;
      case Kind of
        3:
          begin
            Flags := R.ReadUInt32;
            if Path = '/secret' then
              Status(3, 'Permission denied')
            else if (I < 0) and (Flags and SFTP_CREATE = 0) then
              Status(2, 'No such file')
            else if (I >= 0) and (Flags and SFTP_EXCLUSIVE <> 0) then
              Status(4, 'Failure')
            else
            begin
              if I < 0 then
                Put(Path, False);
              if Flags and SFTP_TRUNCATE <> 0 then
                FFiles[Find(Path)].Data := '';
              Send(102, SshKeys.PutString(Path));
            end;
          end;
        4:
          begin
            Listed := '';
            Status(0, '');
          end;
        5:
          begin
            Offset := R.ReadUInt64;
            { short answers, as the protocol allows }
            Part := Copy(FFiles[I].Data, Offset + 1, R.ReadUInt32 - 1);
            if FFiles[I].IsDir then
              Status(4, 'Failure')
            else if Part = '' then
              Part := Copy(FFiles[I].Data, Offset + 1, 1);
            if not FFiles[I].IsDir then
              if Part = '' then
                Status(1, 'End of file')
              else
                Send(103, SshKeys.PutString(Part));
          end;
        6:
          begin
            Offset := R.ReadUInt64;
            Part := R.ReadString;
            if Path = '/full' then
            begin
              Status(4, 'Failure');
              Continue;
            end;
            if Length(FFiles[I].Data) < Offset + Length(Part) then
              SetLength(FFiles[I].Data, Offset + Length(Part));
            if Part <> '' then
              Move(Part[1], FFiles[I].Data[Offset + 1], Length(Part));
            Status(0, '');
          end;
        7, 8, 17: Send(105, Attributes(I));
        9, 10:
          begin
            Flags := R.ReadUInt32;
            if Flags and 1 <> 0 then
              SetLength(FFiles[I].Data, R.ReadUInt64);
            if Flags and 4 <> 0 then
              FFiles[I].Mode := FFiles[I].Mode and $F000 or
                R.ReadUInt32 and $FFF;
            if Flags and 8 <> 0 then
            begin
              R.ReadUInt32;
              FFiles[I].Time := R.ReadUInt32;
            end;
            Status(0, '');
          end;
        11: Send(102, SshKeys.PutString(Path));
        12:
          if Listed = Path then
            Status(1, 'End of file')
          else
          begin
            Listed := Path;
            if Path <> '/' then
              Path := Path + '/';
            Fields := SshKeys.PutString('.') + SshKeys.PutString('.') +
              Attributes(I) + SshKeys.PutString('..') +
              SshKeys.PutString('..') + Attributes(I);
            Count := 2;
            for J := 1 to High(FFiles) do
              if (Pos(Path, FFiles[J].Path) = 1) and (Pos('/',
                Copy(FFiles[J].Path, Length(Path) + 1, MaxInt)) = 0) then
              begin
                Part := Copy(FFiles[J].Path, Length(Path) + 1, MaxInt);
                { a name that tries to get out of the folder }
                if Part = 'evil' then
                  Part := '../evil';
                Fields := Fields + SshKeys.PutString(Part) +
                  SshKeys.PutString('long ' + Part) + Attributes(J);
                Inc(Count);
              end;
            Send(104, SshKeys.PutUInt32(Count) + Fields);
          end;
        13, 15:
          begin
            System.Delete(FFiles, I, 1);
            Status(0, '');
          end;
        14:
          if I >= 0 then
            Status(4, 'Failure')
          else
          begin
            Put(Path, True);
            Status(0, '');
          end;
        16: Send(104, SshKeys.PutUInt32(1) + SshKeys.PutString(Path) +
          SshKeys.PutString(Path) + SshKeys.PutUInt32(0));
        18:
          begin
            FFiles[I].Path := ReadPath;
            Status(0, '');
          end;
      else
        Status(8, 'Operation unsupported');
      end;
    until False;
  until False;
end;

{ ---- Goldens ---- }

function B(I: Integer): string;
begin
  Result := Cryptography.FromHex(System.Copy(F[I], 2, Length(F[I])));
end;

procedure Same(const Expected, Actual, What: string);
begin
  TestKit.CheckStr(Expected, Actual, Row + ' ' + What);
end;

procedure DoKey;
var
  K, L: TSshKey;
begin
  K := SshKeys.ParsePrivateKey(B(2));
  TestKit.CheckInt(StrToInt(F[1]), K.Bits, Row + ' bits');
  Same(B(3), K.PublicLine, 'public line');
  Same(B(4), K.Fingerprint, 'fingerprint');
  Same(B(5), K.FingerprintMd5, 'MD5');
  Same(Cryptography.ToHex(B(6)), Cryptography.ToHex(K.Blob), 'blob');
  L := SshKeys.ParsePublicLine(B(3));
  TestKit.Check(L.SameAs(K) and not L.CanSign, Row + ' from the line');
  Same('a comment', L.Comment, 'comment');
  L.Free;
  L := SshKeys.ParsePrivateKey(K.ToOpenSsh);
  Same(K.PrivateKey.ToPem, L.PrivateKey.ToPem, 'own file');
  Same(B(3), L.PublicLine, 'public line of the own file');
  L.Free;
  K.Free;
end;

procedure DoSign;
var
  K: TSshKey;
  Mine, Bad: string;
begin
  K := SshKeys.ParsePrivateKey(B(1));
  TestKit.Check(K.Verify(B(3), B(4), B(2)), Row + ' verify');
  TestKit.Check(not K.Verify(B(3) + ' ', B(4), B(2)), Row + ' other data');
  TestKit.Check(not K.Verify(B(3), B(4), 'other'), Row + ' other algorithm');
  Bad := B(4);
  Bad[Length(Bad) - 3] := Chr(Ord(Bad[Length(Bad) - 3]) xor 4);
  TestKit.Check(not K.Verify(B(3), Bad, B(2)), Row + ' changed');
  TestKit.Check(not K.Verify(B(3), Copy(B(4), 1, 20), B(2)), Row + ' cut');
  Mine := K.Sign(B(3), B(2));
  TestKit.Check(K.Verify(B(3), Mine, B(2)), Row + ' verify own');
  if (K.KeyType = 'ssh-rsa') or (K.KeyType = 'ssh-ed25519') then
    Same(Cryptography.ToHex(B(4)), Cryptography.ToHex(Mine), 'sign');
  K.Free;
end;

procedure DoSame;
var
  K, L: TSshKey;
begin
  K := SshKeys.ParsePrivateKey(B(1));
  L := SshKeys.ParsePrivateKey(B(2), B(3));
  Same(K.PrivateKey.ToPem, L.PrivateKey.ToPem, 'key');
  L.Free;
  if B(3) = '' then
  begin
    { a password that nobody asked for }
    L := SshKeys.ParsePrivateKey(B(2), 'x');
    TestKit.Check(K.SameAs(L), Row + ' needless password');
    L.Free;
  end
  else
  begin
    Row := Row + ' without its password';
    try
      SshKeys.ParsePrivateKey(B(2)).Free;
      TestKit.Check(False, Row);
    except
      on E: EPasswordRequired do
        Same('Private key file is encrypted', E.Message, '');
    end;
  end;
  K.Free;
end;

procedure DoKnown;
var
  H: THostKeys;
  K, Other: TSshKey;
begin
  H := THostKeys.Create;
  K := SshKeys.ParsePublicLine(B(2));
  Other := SshKeys.GenerateSshKey;
  H.LoadText(B(1));
  TestKit.CheckInt(3, H.Count, Row + ' count');
  TestKit.Check(H.Check('plain.example', K) = hkGood, Row + ' name');
  TestKit.Check(H.Check('Plain.Example', K) = hkGood, Row + ' capitals');
  TestKit.Check(H.Check('10.0.0.1', K) = hkGood, Row + ' address');
  TestKit.Check(H.Check('[other.example]:2222', K) = hkGood, Row + ' port');
  TestKit.Check(H.Check('other.example', K) = hkUnknown, Row + ' port 22');
  TestKit.Check(H.Check('plain.example', Other) = hkChanged,
    Row + ' other key');
  Same(B(1), H.ToText, 'text');
  Other.Free;
  K.Free;
  H.Free;
end;

procedure RunGoldens;
var
  I: Integer;
  Got: string;
begin
  for I := 0 to High(GOLDENS) do
  begin
    F := GOLDENS[I].Split([' ']);
    Row := Format('%d %s', [I, F[0]]);
    case F[0] of
      'key': DoKey;
      'sign': DoSign;
      'same': DoSame;
      'known': DoKnown;
      'hash': Same(B(2), SshKeys.HashHost(B(1), Cryptography.StrOf(
        Base64X.B64Decode(B(2).Split(['|'])[2]))), '');
      'locked':
        begin
          Got := '';
          try
            SshKeys.ParsePrivateKey(B(1), 'secret').Free;
          except
            on E: ESshError do
              Got := E.Message;
          end;
          TestKit.Check(Pos('ssh-keygen -p -m PEM', Got) > 0, Row);
        end;
    else
      TestKit.Check(False, 'unknown golden ' + F[0]);
    end;
  end;
end;

{ ---- Encoding and known_hosts ---- }

procedure TestEncoding;
var
  R: TSshReader;
  Got: string;
begin
  { the examples of RFC 4251, section 5 }
  TestKit.CheckStr('00000000', Cryptography.ToHex(SshKeys.PutMpint('')),
    'mpint 0');
  TestKit.CheckStr('0000000809a378f9b2e332a7', Cryptography.ToHex(
    SshKeys.PutMpint(Cryptography.FromHex('09a378f9b2e332a7'))), 'mpint');
  TestKit.CheckStr('000000020080', Cryptography.ToHex(
    SshKeys.PutMpint(#0#$80)), 'mpint 80');
  TestKit.CheckStr('00000009' + Cryptography.ToHex('zlib,none'),
    Cryptography.ToHex(SshKeys.PutNames(['zlib', 'none'])), 'names');
  TestKit.CheckStr('00000000', Cryptography.ToHex(SshKeys.PutNames([])),
    'no names');
  R := SshKeys.NewSshReader(#1#0#0#0#5'abc');
  TestKit.Check(R.ReadBool, 'bool');
  Got := '';
  try
    R.ReadString;
  except
    on E: ESshError do
      Got := E.Message;
  end;
  TestKit.CheckStr('a message ends too early', Got, 'cut string');
  R := SshKeys.NewSshReader(SshKeys.PutUInt64($0102030405060708));
  TestKit.Check(R.ReadUInt64 = $0102030405060708, 'uint64');
  TestKit.Check(R.AtEnd, 'end');
end;

procedure TestKnownHosts;
var
  H: THostKeys;
  A, C: TSshKey;
begin
  A := SshKeys.GenerateSshKey;
  C := SshKeys.GenerateSshKey('ecdsa');
  H := THostKeys.Create;
  H.LoadText('# comment'#10#10'*.lan,!bad.lan ' + A.PublicLine + #10 +
    '@revoked * ' + C.PublicLine + #10'x.org ssh-unknown AAAA'#10 +
    '@cert-authority * ' + A.PublicLine + #10'|1|bad ' + A.PublicLine + #10);
  TestKit.Check(H.Check('a.lan', A) = hkGood, 'wildcard');
  TestKit.Check(H.Check('bad.lan', A) = hkUnknown, 'negated');
  TestKit.Check(H.Check('lan', A) = hkUnknown, 'no match');
  TestKit.Check(H.Check('a.lan', C) = hkRevoked, 'revoked');
  TestKit.CheckInt(1, Length(H.KeyTypes('a.lan')), 'types');
  H.Add('new', C);
  TestKit.Check(H.Check('new', A) = hkUnknown, 'another type');
  TestKit.Check(Pos('new ' + C.KeyType, H.ToText) > 0, 'line of a new host');
  H.Clear;
  H.LoadText(SshKeys.HashHost('h.example') + ' ' + A.PublicLine);
  TestKit.Check(H.Check('h.example', A) = hkGood, 'own hash');
  H.Free;
  A.Free;
  C.Free;
  TestKit.CheckStr('host', SshKeys.HostKeyName('Host', 22), 'port 22');
  TestKit.CheckStr('[host]:23', SshKeys.HostKeyName('Host', 23), 'port 23');
end;

{ ---- Connections ---- }

function NewClient: TSshClient;
begin
  Result := TSshClient.Create;
  Result.MissingHostKeyPolicy := hpAutoAdd;
end;

function Pattern(Size: Integer): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Size);
  for I := 1 to Size do
    Result[I] := Chr((I * 7 + I div 251) and 255);
end;

{ one algorithm of a kind, the rest as usual }
procedure TryWith(const Kex, HostKey, Cipher, Mac: string);
var
  T: TSshTransport;
  O: TSshAlgorithms;
  C: TSshChannel;
  Data: string;
begin
  Row := Kex + ' ' + HostKey + ' ' + Cipher + ' ' + Mac;
  T := TSshTransport.Create(SocketX.CreateConnection('127.0.0.1', Port));
  try
    try
      O := T.Offer;
      if Kex <> '' then
        O.Kex := TStringArray.Create(Kex);
      if HostKey <> '' then
        O.HostKeys := TStringArray.Create(HostKey);
      if Cipher <> '' then
        O.Ciphers := TStringArray.Create(Cipher);
      if Mac <> '' then
        O.Macs := TStringArray.Create(Mac);
      T.Offer := O;
      T.StartClient;
      if Kex <> '' then
        Same(Kex, T.KexName, 'kex');
      if HostKey <> '' then
        Same(HostKey, T.HostKeyAlgorithm, 'host key');
      if Cipher <> '' then
        Same(Cipher, T.CipherIn, 'cipher');
      if Mac <> '' then
        Same(Mac, T.MacOut, 'mac');
      TestKit.Check(T.StrictKex, Row + ' strict');
      T.AuthPassword('andy', 'secret');
      T.RekeyBytes := 50000;
      C := T.OpenSession;
      C.ExecCommand('cat');
      Data := Pattern(150001);
      C.SendAll(Data);
      C.ShutdownWrite;
      TestKit.Check(C.ReadAll = Data, Row + ' echo');
      TestKit.CheckInt(0, C.RecvExitStatus, Row + ' status');
      TestKit.Check(T.KexCount > 2, Row + ' new keys on the way');
    except
      on E: Exception do
        TestKit.Check(False, Row + ': ' + E.Message);
    end;
  finally
    T.Free;
  end;
end;

procedure TestAlgorithms;
var
  A: TSshAlgorithms;
  Name: string;
begin
  A := Ssh.DefaultAlgorithms;
  for Name in A.Kex do
    TryWith(Name, '', '', '');
  for Name in TStringArray.Create('ssh-ed25519', 'ecdsa-sha2-nistp384',
    'rsa-sha2-256', 'rsa-sha2-512') do
    TryWith('', Name, '', '');
  for Name in A.Ciphers do
    TryWith('', '', Name, '');
  for Name in A.Macs do
    TryWith('', '', 'aes256-ctr', Name);
end;

procedure TestClient;
var
  C: TSshClient;
  R: TSshOutput;
  Ch, Second: TSshChannel;
  Data, Text, Got: string;
  I: Integer;
begin
  C := NewClient;
  C.Connect('127.0.0.1', Port, 'andy', 'secret');
  TestKit.Check(C.Transport.IsAuthenticated, 'logged in');
  TestKit.CheckStr('welcome', C.Transport.Banner, 'banner');
  TestKit.CheckInt(1, C.HostKeys.Count, 'host added');
  R := C.Exec('hello');
  TestKit.CheckStr('andy says hello', R.StdOut, 'exec');
  R := C.Exec('fail');
  TestKit.CheckStr('out err 3', R.StdOut + ' ' + R.StdErr + ' ' +
    IntToStr(R.ExitStatus), 'exec with an error');
  Data := Pattern(3000000);
  TestKit.Check(C.Exec('cat', Data).StdOut = Data, '3 MB both ways');
  TestKit.CheckInt(5000000, Length(C.Exec('much').StdOut),
    'more than a window');

  Ch := C.Transport.OpenSession;
  Ch.SetEnvironment('LANG', 'C');
  Ch.ExecCommand('env');
  TestKit.CheckStr('C', Ch.ReadAll, 'environment');
  TestKit.CheckStr('', Ch.Recv(10), 'after the end');

  Ch := C.InvokeShell('xterm', 100, 40);
  Text := '';
  while Pos('router#', Text) = 0 do
    Text := Text + Ch.Recv(100);
  TestKit.CheckStr('xterm 100x40'#13#10'router#', Text, 'shell');
  Ch.SendAll('show'#10);
  Text := '';
  while Pos('router#', Text) = 0 do
    Text := Text + Ch.Recv(3);
  TestKit.CheckStr('show'#10'you typed show'#13#10'router#', Text,
    'shell command');
  TestKit.CheckStr('', Ch.RecvAvailable, 'nothing more');
  Ch.Timeout := 0.05;
  Got := '';
  try
    Ch.Recv(1);
  except
    on E: EPyTimeoutError do
      Got := E.Message;
  end;
  TestKit.CheckStr('timed out', Got, 'timeout');
  Ch.Timeout := -1;
  Ch.SendAll('exit'#10);
  TestKit.CheckInt(0, Ch.RecvExitStatus, 'end of the shell');

  { two channels: the server starts the second after the first }
  Ch := C.ExecCommand('wait');
  Second := C.ExecCommand('later');
  Ch.ShutdownWrite;
  TestKit.CheckStr('andy says later', Second.ReadAll, 'second channel');
  Got := '';
  try
    C.Transport.OpenSession.InvokeSubsystem('none');
  except
    on E: ESshError do
      Got := E.Message;
  end;
  TestKit.CheckStr('the server refused the request subsystem', Got,
    'unknown subsystem');
  Got := '';
  try
    C.Transport.OpenDirectTcpip('localhost', 1);
  except
    on E: ESshError do
      Got := E.Message;
  end;
  TestKit.CheckStr('the channel was refused: not allowed', Got,
    'forwarding');
  { closed channels do not add up on the server }
  for I := 1 to 120 do
    if C.Exec('x').StdOut <> 'andy says x' then
      TestKit.Check(False, 'command ' + IntToStr(I));
  C.Transport.SendIgnore;
  C.Transport.Rekey;
  TestKit.CheckStr('andy says y', C.Exec('y').StdOut, 'after Rekey');
  C.Close;
  Got := '';
  try
    C.Exec('x');
  except
    on E: ESshError do
      Got := E.Message;
  end;
  TestKit.CheckStr('SSH session not active', Got, 'after Close');
  C.Free;
end;

function LoginError(C: TSshClient; const User, Password: string;
  Key: TSshKey): string;
begin
  Result := '';
  try
    C.Connect('127.0.0.1', Port, User, Password, Key);
  except
    on E: ESshAuthError do
      Result := E.Message + ' ' + E.AllowedMethods;
    on E: EBadHostKey do
      Result := 'host: ' + E.Message;
  end;
end;

procedure TestLogin;
var
  C: TSshClient;
  T: TSshTransport;
  K: TSshKey;
  I: Integer;
  Got, Name: string;
begin
  C := NewClient;
  TestKit.CheckStr('Authentication failed. publickey,password',
    LoginError(C, 'andy', 'wrong', nil), 'wrong password');
  TestKit.CheckStr('Authentication failed. publickey,password',
    LoginError(C, 'eve', 'secret', nil), 'wrong user');
  TestKit.CheckStr('', LoginError(C, 'andy', '', Server.UserKey),
    'right key');
  K := SshKeys.GenerateSshKey('rsa', 2048);
  TestKit.CheckStr('Authentication failed. publickey,password',
    LoginError(C, 'andy', 'wrong', K), 'wrong key');
  TestKit.CheckStr('', LoginError(C, 'andy', 'secret', K),
    'wrong key, then the password');
  C.Free;

  { the host }
  C := TSshClient.Create;
  Got := LoginError(C, 'andy', 'secret', nil);
  TestKit.Check(Pos(Format('host: Server [127.0.0.1]:%d not found in' +
    ' known_hosts', [Port]), Got) = 1, 'unknown host');
  C.MissingHostKeyPolicy := hpWarn;
  TestKit.CheckStr('', LoginError(C, 'andy', 'secret', nil), 'warning');
  TestKit.Check(Pos('Unknown ssh-ed25519 host key', C.Warning) = 1,
    'its text');
  Name := SshKeys.HostKeyName('127.0.0.1', Port);
  C.HostKeys.Add(Name, K);
  { an RSA key is known, so that is what the client asks for }
  Got := LoginError(C, 'andy', 'secret', nil);
  TestKit.Check(Pos('does not match', Got) > 0, 'changed host key');
  C.HostKeys.Clear;
  K.Free;
  K := C.Transport.RemoteKey;
  C.HostKeys.Add(Name, K);
  K.Free;
  C.MissingHostKeyPolicy := hpReject;
  TestKit.CheckStr('', LoginError(C, 'andy', 'secret', nil), 'known host');
  TestKit.CheckStr('rsa-sha2-512', C.Transport.HostKeyAlgorithm,
    'the known key is asked for');
  C.Free;

  T := TSshTransport.Create(SocketX.CreateConnection('127.0.0.1', Port));
  T.StartClient;
  Got := '';
  try
    T.OpenSession;
  except
    on E: ESshError do
      Got := E.Message;
  end;
  TestKit.CheckStr('SSH session not active', Got, 'session without login');
  T.AuthNone('nobody');
  TestKit.Check(T.IsAuthenticated, 'login without anything');
  T.Free;

  { a server that is asked too often hangs up }
  T := TSshTransport.Create(SocketX.CreateConnection('127.0.0.1', Port));
  T.StartClient;
  Got := '';
  for I := 1 to 10 do
    try
      T.AuthPassword('andy', 'guess');
    except
      on E: ESshAuthError do;
      on E: ESshClosed do
      begin
        Got := IntToStr(I);
        Break;
      end;
    end;
  TestKit.CheckStr('6', Got, 'number of tries');
  T.Free;
end;

procedure TestProtocolErrors;
var
  T: TSshTransport;
  O: TSshAlgorithms;
  S: TPySocket;
  Got: string;
  Report: TSshAuditReport;
begin
  T := TSshTransport.Create(SocketX.CreateConnection('127.0.0.1', Port));
  O := T.Offer;
  O.Ciphers := TStringArray.Create('none-such');
  T.Offer := O;
  Got := '';
  try
    T.StartClient;
  except
    on E: EIncompatiblePeer do
      Got := E.Message;
  end;
  TestKit.CheckStr('Incompatible ssh peer (no acceptable ciphers); the' +
    ' server has: ' + string.Join(', ', Ssh.DefaultAlgorithms.Ciphers), Got,
    'no common cipher');
  T.Free;

  { old algorithms are not offered by the server }
  T := TSshTransport.Create(SocketX.CreateConnection('127.0.0.1', Port));
  T.AllowLegacy;
  O := T.Offer;
  O.Kex := TStringArray.Create('diffie-hellman-group14-sha1');
  T.Offer := O;
  Got := '';
  try
    T.StartClient;
  except
    on E: EIncompatiblePeer do
      Got := Copy(E.Message, 1, 50);
  end;
  TestKit.CheckStr('Incompatible ssh peer (no acceptable kex algorithm', Got,
    'old key exchange');
  T.Free;

  { something that is not SSH }
  S := SocketX.CreateConnection('127.0.0.1', Port, 5);
  S.SendAllStr('GET / HTTP/1.0'#13#10#13#10);
  Got := '';
  try
    repeat
      Got := S.RecvStr(1000);
    until Got = '';
  except
    on E: EPyConnectionError do
      Got := '';
  end;
  TestKit.CheckStr('', Got, 'the server hangs up on HTTP');
  S.Free;
  TestKit.Check(Server.HadError('the other side does not speak SSH'),
    'and says why');

  Report := Ssh.SshAudit('127.0.0.1', Port);
  TestKit.CheckStr('SSH-2.0-PascalSsh_1.0', Report.Version, 'audit version');
  TestKit.Check(Report.StrictKex, 'audit strict');
  TestKit.CheckStr(string.Join(',', Ssh.DefaultAlgorithms.Macs),
    string.Join(',', Report.Offer.Macs), 'audit macs');
  TestKit.Check(Pos('[weak]', Ssh.SshAuditText(Report)) = 0,
    'nothing weak in the own server');
  TestKit.CheckStr('SHA-1', Ssh.AlgorithmProblem('hmac-sha1'), 'hmac-sha1');
  TestKit.CheckStr('CBC mode, open to CVE-2008-5161',
    Ssh.AlgorithmProblem('aes128-cbc'), 'aes128-cbc');
  TestKit.CheckStr('', Ssh.AlgorithmProblem('aes128-ctr'), 'aes128-ctr');
end;

{ ---- SFTP ---- }

procedure TestSftp;
var
  C: TSshClient;
  S: TSftpClient;
  X: TSftpFile;
  A: TSftpAttributesArray;
  Data, Dir, Got: string;
begin
  C := NewClient;
  C.Connect('127.0.0.1', Port, 'andy', 'secret');
  S := TSftpClient.Create(C);
  Data := Pattern(1200000);
  S.WriteFile('big', Data);
  TestKit.Check(S.ReadFile('big') = Data, 'there and back');
  S.WriteFile('empty', '');
  TestKit.CheckStr('', S.ReadFile('empty'), 'empty file');
  TestKit.CheckInt64(1200000, S.Stat('big').Size, 'size');
  TestKit.CheckStr('big,empty', string.Join(',', S.ListDir), 'listing');
  A := S.ListDirAttr;
  TestKit.CheckStr('long big', A[0].LongName, 'long name');
  TestKit.Check(A[0].HasMode and not A[0].HasOwner, 'attributes');
  TestKit.CheckStr('-rw-r--r--', Sftp.ModeString(A[0].Mode), 'mode');
  TestKit.CheckStr('drwxr-xr-x', Sftp.ModeString(S.Stat('/').Mode),
    'mode of a folder');
  S.ChMod('big', &4751);
  TestKit.CheckStr('-rwsr-x--x', Sftp.ModeString(S.Stat('big').Mode),
    'chmod');
  S.Utime('big', 5, 6);
  TestKit.CheckInt64(6, S.Stat('big').ModifyTime, 'utime');
  S.Truncate('big', 3);
  TestKit.CheckInt(3, Length(S.ReadFile('big')), 'truncate');

  S.MakeDirs('a/b/c');
  TestKit.Check(S.IsDir('a/b/c') and not S.IsFile('a/b/c'), 'folders');
  S.MakeDirs('a/b/c');
  S.ChDir('a/b');
  TestKit.CheckStr('/a/b', S.GetCwd, 'current folder');
  X := S.OpenMode('f', 'w');
  X.Write('hello');
  X.Write(' world');
  X.Position := 0;
  X.Write('J');
  X.Free;
  X := S.OpenMode('f');
  TestKit.CheckStr('Jel', X.Read(3), 'read');
  X.Position := 6;
  TestKit.CheckStr('world', X.ReadAll, 'read all');
  TestKit.CheckStr('', X.Read(1), 'read at the end');
  X.Free;
  Got := '';
  try
    S.OpenMode('f', 'x').Free;
  except
    on E: ESftpError do
      Got := IntToStr(E.Status);
  end;
  TestKit.CheckStr('4', Got, 'exclusive');
  Got := '';
  try
    S.OpenMode('f', 'q').Free;
  except
    on E: EPyValueError do
      Got := E.Message;
  end;
  TestKit.CheckStr('invalid mode: ''q''', Got, 'mode q');
  S.Rename('f', 'g');
  TestKit.Check(S.Exists('g') and not S.Exists('f'), 'rename');
  Got := '';
  try
    S.ReadFile('f');
  except
    on E: EPyFileNotFoundError do
      Got := E.Message;
  end;
  TestKit.CheckStr('[Errno 2] No such file', Got, 'missing file');
  Got := '';
  try
    S.WriteFile('/secret', 'x');
  except
    on E: EPyPermissionError do
      Got := E.Message;
  end;
  TestKit.CheckStr('[Errno 13] Permission denied', Got, 'forbidden');
  Got := '';
  try
    S.WriteFile('/full', Pattern(300000));
  except
    on E: ESftpError do
      Got := E.Message;
  end;
  TestKit.CheckStr('Failure', Got, 'write that fails');
  S.ChDir('');

  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'ssh_test_' +
    Cryptography.ToHex(Cryptography.RandomBytes(6));
  S.GetTree('/a', Dir);
  TestKit.Check(FileExists(Dir + DirectorySeparator + 'b' +
    DirectorySeparator + 'g'), 'tree from the server');
  S.PutTree(Dir, '/copy/x');
  TestKit.CheckStr('Jello world', S.ReadFile('/copy/x/b/g'),
    'tree to the server');
  SysUtils.DeleteFile(Dir + DirectorySeparator + 'b' + DirectorySeparator +
    'g');
  SysUtils.RemoveDir(Dir + DirectorySeparator + 'b' + DirectorySeparator +
    'c');
  SysUtils.RemoveDir(Dir + DirectorySeparator + 'b');
  S.MkDir('/bad');
  S.WriteFile('/bad/evil', 'x');
  Got := '';
  try
    S.GetTree('/bad', Dir);
  except
    on E: ESftpError do
      Got := E.Message;
  end;
  TestKit.CheckStr('the server sent a bad file name: ''../evil''', Got,
    'a name that leads out');
  SysUtils.RemoveDir(Dir);
  TestKit.Check(not DirectoryExists(Dir), 'nothing left behind');
  S.Remove('/bad/evil');
  S.RmDir('/bad');
  TestKit.Check(not S.Exists('/bad'), 'rmdir');
  S.Free;
  TestKit.CheckStr('andy says z', C.Exec('z').StdOut, 'after SFTP');
  C.Free;
end;

procedure MakeServer(const Host: string; AtPort: Integer);
begin
  Server := TTestServer.Create;
  Server.Banner := 'welcome';
  Server.UserKey := SshKeys.GenerateSshKey;
  Server.AddHostKey(SshKeys.GenerateSshKey);
  Server.AddHostKey(SshKeys.GenerateSshKey('rsa', 2048));
  Server.AddHostKey(SshKeys.GenerateSshKey('ecdsa', 384));
  Port := Server.Start(Host, AtPort);
end;

begin
  if ParamStr(1) = 'serve' then
  begin
    MakeServer('127.0.0.1', StrToInt(ParamStr(2)));
    WriteLn(Server.UserKey.ToOpenSsh);
    Flush(Output);
    repeat
      Sleep(1000);
    until False;
  end;
  RunGoldens;
  TestEncoding;
  TestKnownHosts;
  MakeServer('127.0.0.1', 0);
  TestAlgorithms;
  TestClient;
  TestLogin;
  TestProtocolErrors;
  TestSftp;
  Server.Free;
  Halt(TestKit.TestFinish);
end.
