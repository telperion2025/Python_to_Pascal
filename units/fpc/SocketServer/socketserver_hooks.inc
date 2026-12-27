{ The hooks of the servers in test_SocketServer, in two parts: their
  declaration, and their bodies for the class HOOKED. }
{$IFDEF DECLARATION}
  protected
    procedure InitAttributes; override;
    procedure PrintError(const Line: string); override;
  public
    procedure ServerBind; override;
    procedure ServerActivate; override;
    function GetRequest(out ClientAddress: TSockAddress): TServerRequest;
      override;
    procedure HandleTimeout; override;
    function VerifyRequest(Request: TServerRequest;
      const ClientAddress: TSockAddress): Boolean; override;
    procedure ProcessRequest(Request: TServerRequest;
      const ClientAddress: TSockAddress); override;
    procedure ProcessRequestThread(Request: TServerRequest;
      const ClientAddress: TSockAddress); override;
    procedure FinishRequest(Request: TServerRequest;
      const ClientAddress: TSockAddress); override;
    procedure ShutdownRequest(Request: TServerRequest); override;
    procedure CloseRequest(Request: TServerRequest); override;
    procedure ServiceActions; override;
    procedure ServerClose; override;
{$ELSE}
procedure HOOKED.InitAttributes;
begin
  inherited InitAttributes;
  SetAttributes(Self);
end;

procedure HOOKED.PrintError(const Line: string);
begin
  Log('handle_error'#10 + Hide(StringReplace(NoFrames(Line), LineEnding, #10,
    [rfReplaceAll])));
end;

procedure HOOKED.ServerBind;
begin
  Log('server_bind');
  inherited ServerBind;
end;

procedure HOOKED.ServerActivate;
begin
  Log('server_activate');
  inherited ServerActivate;
end;

function HOOKED.GetRequest(out ClientAddress: TSockAddress): TServerRequest;
begin
  Log('get_request');
  if HasOption('getfails') then
    raise EPyOSError.Create('no request');
  if HasOption('geterror') then
    raise EPyValueError.Create('bad request');
  Result := inherited GetRequest(ClientAddress);
end;

procedure HOOKED.HandleTimeout;
begin
  Log('handle_timeout');
  inherited HandleTimeout;
end;

function HOOKED.VerifyRequest(Request: TServerRequest;
  const ClientAddress: TSockAddress): Boolean;
begin
  Log('verify_request ' + NameOf(ClientAddress));
  Result := inherited VerifyRequest(Request, ClientAddress) and
    not HasOption('deny');
end;

procedure HOOKED.ProcessRequest(Request: TServerRequest;
  const ClientAddress: TSockAddress);
begin
  Log('process_request ' + NameOf(ClientAddress));
  inherited ProcessRequest(Request, ClientAddress);
end;

procedure HOOKED.ProcessRequestThread(Request: TServerRequest;
  const ClientAddress: TSockAddress);
begin
  NoteClient(ClientAddress);
  inherited ProcessRequestThread(Request, ClientAddress);
end;

procedure HOOKED.FinishRequest(Request: TServerRequest;
  const ClientAddress: TSockAddress);
begin
  Log('finish_request ' + NameOf(ClientAddress));
  inherited FinishRequest(Request, ClientAddress);
end;

procedure HOOKED.ShutdownRequest(Request: TServerRequest);
begin
  Log('shutdown_request');
  inherited ShutdownRequest(Request);
end;

procedure HOOKED.CloseRequest(Request: TServerRequest);
begin
  Log('close_request');
  inherited CloseRequest(Request);
end;

procedure HOOKED.ServiceActions;
begin
  Serviced := True;
  inherited ServiceActions;
end;

procedure HOOKED.ServerClose;
begin
  Log('server_close');
  inherited ServerClose;
end;
{$ENDIF}
