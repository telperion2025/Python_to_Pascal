program ssh_demo;

{ SSH in the shape of paramiko: a server of this program on the loopback,
  and a client that checks its key, logs in, runs commands and asks which
  algorithms the server has. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, SshKeys, Ssh;

type
  TRouter = class(TSshServer)
  public
    function CheckPassword(const User, Password: string): Boolean; override;
    function Exec(Channel: TSshChannel; const Command: string): Integer;
      override;
  end;

function TRouter.CheckPassword(const User, Password: string): Boolean;
begin
  Result := (User = 'admin') and (Password = 'example');
end;

function TRouter.Exec(Channel: TSshChannel; const Command: string): Integer;
begin
  Result := 0;
  if Command = 'show version' then
    Channel.SendAll('Router OS 1.0, up 3 days')
  else
  begin
    Channel.SendStderr('unknown command: ' + Command);
    Result := 1;
  end;
end;

procedure Run(Client: TSshClient; const Command: string);
var
  Answer: TSshOutput;
begin
  Answer := Client.Exec(Command);
  WriteLn(Command, ' -> ', Answer.StdOut, Answer.StdErr, ' (status ',
    Answer.ExitStatus, ')');
end;

var
  Router: TRouter;
  Client: TSshClient;
  HostKey: TSshKey;
  Port: Integer;
  Report: TSshAuditReport;
begin
  Router := TRouter.Create;
  HostKey := SshKeys.GenerateSshKey;
  Router.AddHostKey(HostKey);
  Port := Router.Start('127.0.0.1', 0);
  Client := TSshClient.Create;
  try
    try
      Client.Connect('127.0.0.1', Port, 'admin', 'example');
    except
      on E: EBadHostKey do
        WriteLn('Refused, because the key of the host is not known yet');
    end;
    { what a line of ~/.ssh/known_hosts does }
    Client.HostKeys.Add(SshKeys.HostKeyName('127.0.0.1', Port), HostKey);
    Client.Connect('127.0.0.1', Port, 'admin', 'example');
    WriteLn('Logged in over ', Client.Transport.KexName, ' and ',
      Client.Transport.CipherIn);
    Run(Client, 'show version');
    Run(Client, 'reload');
    Client.Close;

    Report := Ssh.SshAudit('127.0.0.1', Port);
    WriteLn('The server says it is ', Report.Version, ' and offers ',
      Length(Report.Offer.Ciphers), ' ciphers');
  finally
    Client.Free;
    Router.Free;
  end;
end.
