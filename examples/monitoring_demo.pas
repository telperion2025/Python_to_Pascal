program monitoring_demo;

{ Watching a network, without one: an SNMP agent answers over the loopback,
  its counters give the load of the interfaces, NetFlow records give the
  busiest hosts, and what is known of the neighbours is drawn as a graph. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Snmp, NetFlow, Graphviz;

type
  { the made-up router: its counters grow each time they are read }
  TRouter = class
  private
    FReadings: Integer;
  public
    procedure Refresh(Agent: TSnmpAgent);
  end;

{ used by the thread that serves }
var
  Agent: TSnmpAgent;
  Stopping: Boolean;

{ the counters go up by 1000000 and 250000 bytes each time }
procedure TRouter.Refresh(Agent: TSnmpAgent);
begin
  Inc(FReadings);
  Agent.Put(Snmp.Counter32Bind('ifInOctets.1', 1000000 * FReadings));
  Agent.Put(Snmp.Counter32Bind('ifInOctets.2', 250000 * FReadings));
end;

{ the thread of the agent: answers one question after the other. It waits 0.05
  seconds at most, so that it notices Stopping }
function Serve(Unused: Pointer): PtrInt;
begin
  while not Stopping do
    Agent.ServeOne(0.05);
  Result := 0;
end;

{ the part of the management station }
procedure ReadRouter;
const
  { as if so many seconds had passed between the two readings }
  SECONDS = 10;
var
  Client: TSnmpClient;
  Names, First, Second: TSnmpBinds;
  I: Integer;
begin
  Client := TSnmpClient.Create('127.0.0.1', 'public', svV2c, Agent.Port);
  try
    WriteLn('Router ', Client.Get('sysName.0').Text);
    WriteLn('  ', Client.Get('sysDescr.0').ToString);
    { all names below ifDescr, one for each interface }
    Names := Client.Walk('ifDescr');
    First := Client.Get(['ifInOctets.1', 'ifInOctets.2']);
    { a real program would wait here }
    Second := Client.Get(['ifInOctets.1', 'ifInOctets.2']);
    for I := 0 to High(Names) do
      { bytes become bits, and the difference is divided by the time }
      WriteLn('  ', Names[I].Text, ': ',
        (Second[I].AsInt - First[I].AsInt) * 8 div SECONDS div 1000,
        ' kbit/s');
  finally
    Client.Free;
  end;
end;

{ what a router would send about its connections }
procedure ReadFlows;
var
  Sent, Received: TFlowPacket;
  Decoder: TFlowDecoder;
  Table: TFlowTable;
  Total: TFlowTotal;
begin
  Sent := Default(TFlowPacket);
  Sent.Version := 5;
  SetLength(Sent.Flows, 3);
  { addresses and ports, the protocol (6 TCP, 17 UDP), packets and bytes }
  Sent.Flows[0] := NetFlow.MakeFlow('10.0.0.5', 40000, '192.0.2.8', 443, 6,
    90, 120000);
  Sent.Flows[1] := NetFlow.MakeFlow('10.0.0.7', 40001, '192.0.2.9', 53, 17,
    1, 70);
  Sent.Flows[2] := NetFlow.MakeFlow('10.0.0.5', 40002, '192.0.2.9', 80, 6,
    10, 4000);
  Decoder := TFlowDecoder.Create;
  { adds up by the address of the sender }
  Table := TFlowTable.Create(fySource);
  try
    { there and back: packed as a packet of version 5 and taken apart again }
    Received := Decoder.Decode(NetFlow.EncodeVersion5(Sent));
    WriteLn('Flows');
    WriteLn('  ', Received.Flows[0].ToString);
    Table.Add(Received.Flows);
    WriteLn('Busiest hosts');
    for Total in Table.Top(5) do
      WriteLn('  ', Total.Key, ' ', Total.Octets, ' bytes');
  finally
    Table.Free;
    Decoder.Free;
  end;
end;

{ only the text for the program dot is made, no picture }
procedure DrawNeighbours;
var
  Graph: TGraph;
begin
  Graph := TGraph.Create('network');
  try
    Graph.Attr(agNode, ['shape', 'box']);
    Graph.Node('r1', 'edge router');
    { the text at a line is the port }
    Graph.Edge('r1', 'r2', 'Gi0/1');
    Graph.Edge('r1', 's1', 'Gi0/2');
    Graph.Edge('r2', 's1');
    Write(Graph.Source);
  finally
    Graph.Free;
  end;
end;

var
  Router: TRouter;
  Thread: TThreadID;
begin
  Router := TRouter.Create;
  Agent := TSnmpAgent.Create('public');
  try
    Agent.Put(Snmp.StringBind('sysName.0', 'r1.example.net'));
    Agent.Put(Snmp.StringBind('sysDescr.0', 'a made-up router'));
    Agent.Put(Snmp.StringBind('ifDescr.1', 'Gi0/1'));
    Agent.Put(Snmp.StringBind('ifDescr.2', 'Gi0/2'));
    { called before each question is answered, so the counters move }
    Agent.OnRefresh := @Router.Refresh;
    { 0: the system chooses a free port }
    Agent.Listen('127.0.0.1', 0);
    Thread := BeginThread(@Serve);
    ReadRouter;
    { the thread ends after the question it is waiting for }
    Stopping := True;
    WaitForThreadTerminate(Thread, 0);
    CloseThread(Thread);
  finally
    Agent.Free;
    Router.Free;
  end;
  ReadFlows;
  DrawNeighbours;
end.
