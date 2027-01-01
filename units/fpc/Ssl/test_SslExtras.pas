program test_SslExtras;

{ Console test runner for what is beside the connections of Ssl: the enums
  of the unit SslEnums, the warnings, the exceptions of SNI callbacks and
  the classes of sockets. The steps in sslextras_goldens.inc ran in
  CPython 3.12 first; src/ssl_extras_goldens.py explains them.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  Json, Enum, Warnings, ContextLib, SocketX, Ssl, SslEnums, ServerKit;

type
  TCertFile = record
    Name, Text: string;
  end;

{$I ssl_certs.inc}
{$I sslextras_goldens.inc}

const
  ENUM_NAMES: array[TSslEnumKind] of string = ('TLSVersion',
    '_TLSContentType', '_TLSAlertType', '_TLSMessageType', '_SSLMethod',
    'Options', 'AlertDescription', 'SSLErrorNumber', 'VerifyFlags',
    'VerifyMode');
  CERT_NAME = 'keycert3.pem';

var
  Passed, Failed: Integer;
  { what the hook for SNI callbacks saw }
  Seen: string;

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

procedure Add(var S: string; const Part: string);
begin
  if S <> '' then
    S := S + '; ';
  S := S + Part;
end;

function KindOf(const Name: string): TSslEnumKind;
begin
  for Result := Low(TSslEnumKind) to High(TSslEnumKind) do
    if ENUM_NAMES[Result] = Name then
      Exit;
  raise Exception.Create('unknown enum ' + Name);
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else if E is EEnumValueError then
    Result := 'ValueError'
  else if E is EWarning then
    Result := Warnings.CategoryDisplayName(E.ClassType)
  else
    Result := E.ClassName;
  Result := Result + ': ' + E.Message;
end;

function MembersStep(const Name: string): string;
var
  T: TEnumType;
  Member: string;
begin
  T := SslEnums.SslEnum(KindOf(Name));
  Result := '';
  for Member in T.MemberNames do
  begin
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + Member + '=' + T.ByName(Member).ToRepr;
  end;
end;

function EnumStep(const Name: string; Value: Int64): string;
var
  M: TEnumMember;
begin
  try
    M := SslEnums.SslEnumMember(KindOf(Name), Value);
    Result := M.ToRepr + ' ' + M.ToStr;
  except
    on E: EEnumError do
      Result := ErrorText(E);
  end;
end;

function ContextStep(const Purpose: TPurpose): string;
var
  C: TSSLContext;
begin
  C := Ssl.CreateDefaultContext(Purpose);
  try
    Result := SslEnums.SslEnumRepr(seSSLMethod, C.Protocol) + '; ' +
      SslEnums.SslEnumRepr(seOptions, C.Options) + '; ' +
      SslEnums.SslEnumRepr(seVerifyFlags, C.VerifyFlags) + '; ' +
      SslEnums.SslEnumRepr(seVerifyMode, C.VerifyMode) + '; ' +
      SslEnums.SslEnumRepr(seTLSVersion, C.MinimumVersion) + '; ' +
      SslEnums.SslEnumRepr(seTLSVersion, C.MaximumVersion);
  finally
    C.Free;
  end;
end;

{ ---- warnings ---- }

{ what may give a warning }
procedure Act(const Verb, Arg: string);
var
  C: TSSLContext;
  A, B: TMemoryBIO;
  O: TSSLObject;
begin
  if Verb = 'new' then
  begin
    if Arg = '' then
      C := TSSLContext.Create
    else
      C := TSSLContext.Create(StrToInt(Arg));
    C.Free;
    Exit;
  end;
  A := nil;
  B := nil;
  O := nil;
  C := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
  try
    { only takes options away, so there is no warning }
    C.Options := OP_ALL;
    case Verb of
      'options': C.Options := StrToInt64(Arg);
      'min': C.MinimumVersion := StrToInt64(Arg);
      'max': C.MaximumVersion := StrToInt64(Arg);
      'npn':
        if Arg = '' then
          C.SetNpnProtocols([])
        else
          C.SetNpnProtocols(Arg.Split([',']));
      'selnpn':
        begin
          A := TMemoryBIO.Create;
          B := TMemoryBIO.Create;
          O := C.WrapBio(A, B, False, 'x');
          O.SelectedNpnProtocol;
        end;
    end;
  finally
    O.Free;
    A.Free;
    B.Free;
    C.Free;
  end;
end;

function WarningStep(Verb: string; const Arg: string): string;
var
  Log: TCatchWarnings;
  Action: TWarnAction;
  I: Integer;
  Failure: string;
begin
  Action := waAlways;
  if Verb[1] = '!' then
  begin
    Action := waError;
    Delete(Verb, 1, 1);
  end;
  Failure := '';
  Log := TCatchWarnings.CreateFilter(Warnings.DefaultWarnings, True, Action);
  try
    Log.Enter;
    try
      Act(Verb, Arg);
    except
      on E: Exception do
        Failure := ErrorText(E);
    end;
    Log.Exit(Default(TContextExcInfo));
    Result := '';
    for I := 0 to Log.RecordCount - 1 do
      Add(Result, Warnings.CategoryDisplayName(Log.GetRecord(I).Category) +
        ': ' + Log.GetRecord(I).Message);
  finally
    Log.Free;
  end;
  if Failure <> '' then
    Add(Result, Failure);
end;

{ ---- SNI callbacks that raise, and classes of the context ---- }

type
  TSniRaise = class
    Words: string;
    function Call(Sock: TObject; const ServerName: string;
      HasName: Boolean; Ctx: TSSLContext): Integer;
  end;

  { a class of the program for SSLObjectClass }
  TMyObject = class(TSSLObject)
  end;
  TMySocket = class(TSSLSocket)
  end;

function TSniRaise.Call(Sock: TObject; const ServerName: string;
  HasName: Boolean; Ctx: TSSLContext): Integer;
begin
  Result := SniOk;
  if (Sock <> nil) and HasName and (ServerName <> '') and (Ctx <> nil) then
    raise EPyValueError.Create(Words);
end;

procedure NoteUnraisable(E: Exception; const Where: string);
begin
  Add(Seen, ErrorText(E));
  if Where = '' then
    Add(Seen, 'no place');
end;

procedure TryHandshake(O: TSSLObject);
begin
  try
    O.DoHandshake;
  except
    on E: ESSLWantReadError do ;
    on E: ESSLError do
      Add(Seen, E.Reason);
  end;
end;

function SniStep(const Words: string): string;
var
  S, C: TSSLContext;
  A, B: TMemoryBIO;
  Client, Server: TSSLObject;
  Callback: TSniRaise;
  Before: TSslUnraisableHook;
begin
  Seen := '';
  Before := SslUnraisableHook;
  SslUnraisableHook := @NoteUnraisable;
  Callback := TSniRaise.Create;
  Callback.Words := Words;
  S := TSSLContext.Create(PROTOCOL_TLS_SERVER);
  C := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
  A := TMemoryBIO.Create;
  B := TMemoryBIO.Create;
  Client := nil;
  Server := nil;
  try
    S.LoadCertChain(CERT_NAME);
    S.SniCallback := @Callback.Call;
    S.SSLObjectClass := TMyObject;
    C.CheckHostname := False;
    C.VerifyMode := CERT_NONE;
    Client := C.WrapBio(A, B, False, 'localhost');
    Server := S.WrapBio(B, A, True);
    Check('class of an object', Client.ClassName + ' ' + Server.ClassName,
      'TSSLObject TMyObject');
    TryHandshake(Client);
    TryHandshake(Server);
    TryHandshake(Client);
  finally
    SslUnraisableHook := Before;
    Client.Free;
    Server.Free;
    A.Free;
    B.Free;
    C.Free;
    S.Free;
    Callback.Free;
  end;
  Result := Seen;
end;

procedure TestSocketClass;
var
  C: TSSLContext;
  Plain: TPySocket;
  Wrapped: TSSLSocket;
begin
  C := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
  Plain := TPySocket.Create(AF_INET, SOCK_STREAM);
  Wrapped := nil;
  try
    C.SSLSocketClass := TMySocket;
    Wrapped := C.WrapSocket(Plain, False, 'localhost');
    Check('class of a socket', Wrapped.ClassName, 'TMySocket');
  finally
    Wrapped.Free;
    Plain.Free;
    C.Free;
  end;
end;

{ ---- the steps ---- }

function RunStep(const Step: string): string;
var
  A: TStringArray;
begin
  A := Step.Split(['|']);
  case A[0] of
    'members': Result := MembersStep(A[1]);
    'enum': Result := EnumStep(A[1], StrToInt64(A[2]));
    'context':
      if A[1] = 'server' then
        Result := ContextStep(PurposeServerAuth)
      else
        Result := ContextStep(PurposeClientAuth);
    'purpose':
      if A[1] = 'SERVER_AUTH' then
        Result := SslEnums.PurposeRepr(PurposeServerAuth) + ' ' +
          SslEnums.PurposeStr(PurposeServerAuth)
      else
        Result := SslEnums.PurposeRepr(PurposeClientAuth) + ' ' +
          SslEnums.PurposeStr(PurposeClientAuth);
    'sni': Result := SniStep(A[1]);
  else
    Result := WarningStep(A[0], KitArg(A, 1));
  end;
end;

procedure WriteCert;
var
  I: Integer;
  F: TFileStream;
begin
  for I := 0 to High(CERT_FILES) do
    if CERT_FILES[I].Name = CERT_NAME then
    begin
      F := TFileStream.Create(CERT_NAME, fmCreate);
      F.WriteBuffer(CERT_FILES[I].Text[1], Length(CERT_FILES[I].Text));
      F.Free;
    end;
end;

var
  I: Integer;
begin
  WriteCert;
  for I := 0 to High(STEPS) do
    Check(STEPS[I].C, RunStep(STEPS[I].C), STEPS[I].R);
  TestSocketClass;
  DeleteFile(CERT_NAME);
  WriteLn('passed: ', Passed, ' failed: ', Failed);
  if Failed > 0 then
    Halt(1);
end.
