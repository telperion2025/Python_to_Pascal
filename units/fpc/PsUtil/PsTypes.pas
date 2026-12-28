unit PsTypes;

{ PsTypes - what the units of the folder PsUtil share: the results, the
  constants and the errors of psutil, and the class that every system's part
  derives from. See PsUtil for how it is used.

  Translated from psutil 7.2.2: _common.py and _ntuples.py (BSD-3-Clause;
  see NOTICE.md and LICENSE-psutil.txt).

  Adaptations:
    - A named tuple is a record. It has the fields of all systems; a field
      that the system does not have is 0 or ''. The comments say which these
      are.
    - None is '' in a text, and a Boolean says when a number is None.
    - The counters of the disks and the network come from the system as
      arrays (TPsCounters), in the order of the fields of the record, so that
      WrapNumbers can work on them.
    - The error of an attribute that a system lacks is
      EPyNotImplementedError.
    - bytes2human, the debug messages and the colored output are left out. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

const
  { Process.Status }
  STATUS_RUNNING = 'running';
  STATUS_SLEEPING = 'sleeping';
  STATUS_DISK_SLEEP = 'disk-sleep';
  STATUS_STOPPED = 'stopped';
  STATUS_TRACING_STOP = 'tracing-stop';
  STATUS_ZOMBIE = 'zombie';
  STATUS_DEAD = 'dead';
  STATUS_WAKE_KILL = 'wake-kill';
  STATUS_WAKING = 'waking';
  STATUS_IDLE = 'idle';
  STATUS_LOCKED = 'locked';
  STATUS_WAITING = 'waiting';
  STATUS_SUSPENDED = 'suspended';
  STATUS_PARKED = 'parked';

  { the status of a connection }
  CONN_ESTABLISHED = 'ESTABLISHED';
  CONN_SYN_SENT = 'SYN_SENT';
  CONN_SYN_RECV = 'SYN_RECV';
  CONN_FIN_WAIT1 = 'FIN_WAIT1';
  CONN_FIN_WAIT2 = 'FIN_WAIT2';
  CONN_TIME_WAIT = 'TIME_WAIT';
  CONN_CLOSE = 'CLOSE';
  CONN_CLOSE_WAIT = 'CLOSE_WAIT';
  CONN_LAST_ACK = 'LAST_ACK';
  CONN_LISTEN = 'LISTEN';
  CONN_CLOSING = 'CLOSING';
  CONN_NONE = 'NONE';
  { Windows only }
  CONN_DELETE_TCB = 'DELETE_TCB';

  NIC_DUPLEX_UNKNOWN = 0;
  NIC_DUPLEX_HALF = 1;
  NIC_DUPLEX_FULL = 2;

  { TPsBattery.SecsLeft }
  POWER_TIME_UNKNOWN = -1;
  POWER_TIME_UNLIMITED = -2;

  { the family of an address, and the kind of a socket }
  AF_UNIX = 1;
  AF_INET = 2;
  AF_INET6 = {$IFDEF WINDOWS}23{$ELSE}10{$ENDIF};
  { the address of the hardware }
  AF_LINK = {$IFDEF WINDOWS}-1{$ELSE}17{$ENDIF};
  SOCK_STREAM = 1;
  SOCK_DGRAM = 2;

  { Linux: IoNice }
  IOPRIO_CLASS_NONE = 0;
  IOPRIO_CLASS_RT = 1;
  IOPRIO_CLASS_BE = 2;
  IOPRIO_CLASS_IDLE = 3;
  { Windows: IoNice }
  IOPRIO_VERYLOW = 0;
  IOPRIO_LOW = 1;
  IOPRIO_NORMAL = 2;
  IOPRIO_HIGH = 3;
  { Windows: Nice }
  ABOVE_NORMAL_PRIORITY_CLASS = $8000;
  BELOW_NORMAL_PRIORITY_CLASS = $4000;
  HIGH_PRIORITY_CLASS = $80;
  IDLE_PRIORITY_CLASS = $40;
  NORMAL_PRIORITY_CLASS = $20;
  REALTIME_PRIORITY_CLASS = $100;

  { Linux: RLimit }
  RLIMIT_CPU = 0;
  RLIMIT_FSIZE = 1;
  RLIMIT_DATA = 2;
  RLIMIT_STACK = 3;
  RLIMIT_CORE = 4;
  RLIMIT_RSS = 5;
  RLIMIT_NPROC = 6;
  RLIMIT_NOFILE = 7;
  RLIMIT_MEMLOCK = 8;
  RLIMIT_AS = 9;
  RLIMIT_LOCKS = 10;
  RLIMIT_SIGPENDING = 11;
  RLIMIT_MSGQUEUE = 12;
  RLIMIT_NICE = 13;
  RLIMIT_RTPRIO = 14;
  RLIMIT_RTTIME = 15;
  RLIM_INFINITY = -1;

type
  { psutil.Error }
  EPsError = class(EPyError)
  public
    HasPid: Boolean;
    Pid, Ppid: Int64;
    { the attributes name and msg }
    ProcName, Msg: string;
    { the text, which is made of the attributes }
    procedure Rebuild;
    function Repr: string; virtual;
    function PyName: string; override;
  end;
  EPsNoSuchProcess = class(EPsError)
  public
    constructor Create(APid: Int64; const AName: string = '';
      const AMsg: string = '');
    function PyName: string; override;
  end;
  EPsZombieProcess = class(EPsNoSuchProcess)
  public
    constructor Create(APid: Int64; const AName: string = '';
      APpid: Int64 = 0; const AMsg: string = '');
    function PyName: string; override;
  end;
  EPsAccessDenied = class(EPsError)
  public
    constructor Create(APid: Int64; const AName: string = '';
      const AMsg: string = '');
    function PyName: string; override;
  end;
  { the time given to Wait is over }
  EPsTimeoutExpired = class(EPsError)
  public
    Seconds: Double;
    constructor Create(const ASeconds: Double; APid: Int64 = -1;
      const AName: string = '');
    function Repr: string; override;
    function PyName: string; override;
  end;

  { seconds }
  TPsCpuTimes = record
    User, System, Idle: Double;
    { Linux }
    Nice, Iowait, Irq, Softirq, Steal, Guest, GuestNice: Double;
    { Windows }
    Interrupt, Dpc: Double;
    { sum() of the tuple }
    function Sum: Double;
  end;
  TPsCpuTimesArray = array of TPsCpuTimes;

  TPsCpuStats = record
    CtxSwitches, Interrupts, SoftInterrupts, Syscalls: Int64;
  end;
  { MHz }
  TPsCpuFreq = record
    Current, Min, Max: Double;
  end;
  TPsCpuFreqArray = array of TPsCpuFreq;

  { bytes }
  TPsVirtualMemory = record
    Total, Available, Used, Free: Int64;
    Percent: Double;
    { Linux }
    Active, Inactive, Buffers, Cached, Shared, Slab: Int64;
    { the fields that could not be determined, of which psutil warns }
    Missing: TStringArray;
  end;
  TPsSwapMemory = record
    Total, Used, Free: Int64;
    Percent: Double;
    { bytes that went in and out of the swap since the start; 0 on Windows }
    Sin, Sout: Int64;
  end;

  TPsDiskUsage = record
    Total, Used, Free: Int64;
    Percent: Double;
  end;
  TPsDiskPart = record
    Device, MountPoint, FsType, Opts: string;
  end;
  TPsDiskPartArray = array of TPsDiskPart;
  TPsDiskIo = record
    Name: string;
    ReadCount, WriteCount, ReadBytes, WriteBytes: Int64;
    { milliseconds }
    ReadTime, WriteTime: Int64;
    { Linux }
    ReadMergedCount, WriteMergedCount, BusyTime: Int64;
  end;
  TPsDiskIoArray = array of TPsDiskIo;

  TPsNetIo = record
    Name: string;
    BytesSent, BytesRecv, PacketsSent, PacketsRecv: Int64;
    ErrIn, ErrOut, DropIn, DropOut: Int64;
  end;
  TPsNetIoArray = array of TPsNetIo;
  { one address of a network card. Broadcast is never set on Windows (see
    PsUtil.NetIfAddrs) }
  TPsNicAddr = record
    Name: string;
    Family: Integer;
    Address, Netmask, Broadcast, Ptp: string;
  end;
  TPsNicAddrArray = array of TPsNicAddr;
  TPsNicStats = record
    Name: string;
    IsUp: Boolean;
    Duplex: Integer;
    { MBit, 0 when it is not known }
    Speed: Int64;
    Mtu: Int64;
    { Linux: 'up,broadcast,running,multicast' }
    Flags: string;
  end;
  TPsNicStatsArray = array of TPsNicStats;

  { Ip is the path of a Unix socket. Without an address both are empty }
  TPsAddr = record
    Ip: string;
    Port: Integer;
  end;
  TPsConnection = record
    { -1 when it is not known, and always on Windows }
    Fd: Integer;
    Family, Kind: Integer;
    LAddr, RAddr: TPsAddr;
    Status: string;
    { -1 when it is not known }
    Pid: Int64;
  end;
  TPsConnectionArray = array of TPsConnection;

  TPsUser = record
    Name, Terminal, Host: string;
    Started: Double;
    { -1 on Windows }
    Pid: Int64;
  end;
  TPsUserArray = array of TPsUser;

  { degrees Celsius. Chip is the key of the dictionary }
  TPsTemperature = record
    Chip, LabelText: string;
    Current, High, Critical: Double;
    HasHigh, HasCritical: Boolean;
  end;
  TPsTemperatureArray = array of TPsTemperature;
  TPsFan = record
    Chip, LabelText: string;
    { turns per minute }
    Current: Int64;
  end;
  TPsFanArray = array of TPsFan;
  TPsBattery = record
    Percent: Double;
    { or one of the two constants POWER_TIME }
    SecsLeft: Int64;
    HasPowerPlugged, PowerPlugged: Boolean;
  end;

  { ---- of one process ---- }

  TPsProcCpuTimes = record
    User, System, ChildrenUser, ChildrenSystem: Double;
    { Linux }
    Iowait: Double;
  end;
  TPsMemory = record
    Rss, Vms: Int64;
    { Linux }
    Shared, Text, Lib, Data, Dirty: Int64;
    { Windows }
    NumPageFaults, PeakWset, Wset, PeakPagedPool, PagedPool: Int64;
    PeakNonpagedPool, NonpagedPool, PageFile, PeakPageFile: Int64;
    Private_: Int64;
    { only from MemoryFullInfo; Uss on both, the others on Linux }
    Uss, Pss, Swap: Int64;
  end;
  { with Grouped, Addr and Perms are empty. Windows has only Rss }
  TPsMemoryMap = record
    Addr, Perms, Path: string;
    Rss, Size, Pss, SharedClean, SharedDirty, PrivateClean: Int64;
    PrivateDirty, Referenced, Anonymous, Swap: Int64;
  end;
  TPsMemoryMapArray = array of TPsMemoryMap;
  TPsIo = record
    ReadCount, WriteCount, ReadBytes, WriteBytes: Int64;
    { Linux }
    ReadChars, WriteChars: Int64;
    { Windows }
    OtherCount, OtherBytes: Int64;
  end;
  TPsThread = record
    Id: Int64;
    UserTime, SystemTime: Double;
  end;
  TPsThreadArray = array of TPsThread;
  TPsIds = record
    Real, Effective, Saved: Int64;
  end;
  TPsIoNice = record
    IoClass, Value: Integer;
  end;
  TPsCtxSwitches = record
    Voluntary, Involuntary: Int64;
  end;
  TPsOpenFile = record
    Path: string;
    { -1 on Windows }
    Fd: Integer;
    { Linux }
    Position: Int64;
    Mode: string;
    Flags: Integer;
  end;
  TPsOpenFileArray = array of TPsOpenFile;
  TPsEnvItem = record
    Name, Value: string;
  end;
  TPsEnviron = array of TPsEnvItem;

  { the counters of one disk or one network card }
  TPsCounters = record
    Name: string;
    Values: TInt64Array;
  end;
  TPsCountersArray = array of TPsCounters;
  TPsPidPair = record
    Pid, Ppid: Int64;
  end;
  TPsPidPairArray = array of TPsPidPair;

  { _psplatform.Process: how a system answers for one process. All methods
    here raise EPyNotImplementedError }
  TPsProcessPart = class
  protected
    FPid: Int64;
  public
    { for the texts of the errors }
    ProcName: string;
    ProcPpid: Int64;
    constructor Create(APid: Int64);
    procedure OneshotEnter; virtual;
    procedure OneshotExit; virtual;
    { what tells two processes with the same number apart }
    function Identity: Double; virtual;
    function Name: string; virtual;
    function Exe: string; virtual;
    function CmdLine: TStringArray; virtual;
    function Environ: TPsEnviron; virtual;
    { '' is None }
    function Terminal: string; virtual;
    function Username: string; virtual;
    function IoCounters: TPsIo; virtual;
    function CpuTimes: TPsProcCpuTimes; virtual;
    function CpuNum: Integer; virtual;
    { False is None }
    function Wait(const Timeout: Double; HasTimeout: Boolean;
      out ExitCode: Int64): Boolean; virtual;
    function CreateTime: Double; virtual;
    function MemoryInfo: TPsMemory; virtual;
    function MemoryFullInfo: TPsMemory; virtual;
    function MemoryMaps: TPsMemoryMapArray; virtual;
    function Cwd: string; virtual;
    function NumCtxSwitches: TPsCtxSwitches; virtual;
    function NumThreads: Integer; virtual;
    function Threads: TPsThreadArray; virtual;
    function NiceGet: Integer; virtual;
    procedure NiceSet(Value: Integer); virtual;
    function IoNiceGet: TPsIoNice; virtual;
    procedure IoNiceSet(IoClass, Value: Integer); virtual;
    procedure RLimitGet(Resource: Integer; out Soft, Hard: Int64); virtual;
    procedure RLimitSet(Resource: Integer; Soft, Hard: Int64); virtual;
    function CpuAffinityGet: TIntArray; virtual;
    procedure CpuAffinitySet(const Cpus: TIntArray); virtual;
    function EligibleCpus: TIntArray; virtual;
    function Status: string; virtual;
    function OpenFiles: TPsOpenFileArray; virtual;
    function NetConnections(const Kind: string): TPsConnectionArray; virtual;
    function NumFds: Integer; virtual;
    function NumHandles: Integer; virtual;
    function Ppid: Int64; virtual;
    function Uids: TPsIds; virtual;
    function Gids: TPsIds; virtual;
    procedure SendSignal(Sig: Integer); virtual;
    procedure Suspend; virtual;
    procedure Resume; virtual;
    procedure Terminate; virtual;
    procedure Kill; virtual;
    property Pid: Int64 read FPid;
  end;

  { _psplatform: how a system answers for the computer. All methods here
    raise EPyNotImplementedError }
  TPsPlatform = class
  public
    function NewProcess(APid: Int64): TPsProcessPart; virtual;
    function Pids: TInt64Array; virtual;
    function PidExists(APid: Int64): Boolean; virtual;
    function PpidMap: TPsPidPairArray; virtual;
    function VirtualMemory: TPsVirtualMemory; virtual;
    function SwapMemory: TPsSwapMemory; virtual;
    function CpuTimes: TPsCpuTimes; virtual;
    function PerCpuTimes: TPsCpuTimesArray; virtual;
    { 0 is None }
    function CpuCountLogical: Integer; virtual;
    function CpuCountCores: Integer; virtual;
    function CpuStats: TPsCpuStats; virtual;
    function CpuFreq: TPsCpuFreqArray; virtual;
    procedure GetLoadAvg(out Load1, Load5, Load15: Double); virtual;
    function DiskUsage(const Path: string): TPsDiskUsage; virtual;
    function DiskPartitions(All: Boolean): TPsDiskPartArray; virtual;
    function DiskIoCounters(PerDisk: Boolean): TPsCountersArray; virtual;
    function NetIoCounters: TPsCountersArray; virtual;
    function NetConnections(const Kind: string): TPsConnectionArray; virtual;
    function NetIfAddrs: TPsNicAddrArray; virtual;
    function NetIfStats: TPsNicStatsArray; virtual;
    function SensorsTemperatures: TPsTemperatureArray; virtual;
    function SensorsFans: TPsFanArray; virtual;
    function SensorsBattery(out Battery: TPsBattery): Boolean; virtual;
    function BootTime: Double; virtual;
    function Users: TPsUserArray; virtual;
  end;

  { WrapNumbers: counters of the system that start again at 0 go on rising
    here. One object for each kind of counters }
  TPsWrapNumbers = class
  private
    FHasOld: Boolean;
    FOld, FReminders: TPsCountersArray;
  public
    function Run(const Input: TPsCountersArray): TPsCountersArray;
    procedure CacheClear;
  end;

{ The families and the kinds of sockets that Kind stands for, 'tcp4' for
  example; False when it is not one of them }
function ConnKind(const Kind: string; out Inet4, Inet6, Unix_, Stream,
  Dgram: Boolean): Boolean;
{ round(X, Digits) }
function RoundTo(const X: Double; Digits: Integer): Double;
{ Used of Total in percent, with one digit; 0 when Total is 0 }
function UsagePercent(const Used, Total: Double): Double;
{ The environment out of 'A=1'#0'B=2'#0. The names are in upper case on
  Windows }
function ParseEnvironBlock(const Data: string; Upper: Boolean): TPsEnviron;
type
  { the letter of a device of Windows with a colon, or '' }
  TPsDriveQuery = function(const Device: string): string;

{ The usual path for one of the kernel of Windows, 'C:\Windows\a.exe' for
  '\Device\HarddiskVolume1\Windows\a.exe' }
function ConvertDosPath(const S: string; Query: TPsDriveQuery): string;
{ An error whose text begins with 'psutil: ' }
function PsNotImplemented(const What: string): EPyNotImplementedError;
{ Adds Item, unless the same connection is in the list }
procedure AddConnection(var List: TPsConnectionArray;
  const Item: TPsConnection);

implementation

uses
  Math, FormatX, Json, PyStr, StringX;

{ ---- errors ---- }

procedure EPsError.Rebuild;
var
  Details: string;
begin
  Details := '';
  if HasPid then
    Details := 'pid=' + IntToStr(Pid);
  if Ppid <> 0 then
    Details := Details + ', ppid=' + IntToStr(Ppid);
  if ProcName <> '' then
    Details := Details + ', name=' + StringX.PythonReprStr(ProcName);
  if Copy(Details, 1, 2) = ', ' then
    Delete(Details, 1, 2);
  if Details <> '' then
    Details := '(' + Details + ')';
  Message := Msg;
  if (Msg <> '') and (Details <> '') then
    Message := Message + ' ';
  Message := Message + Details;
end;

function EPsError.Repr: string;
var
  Details: string;
begin
  Details := '';
  if HasPid then
    Details := 'pid=' + IntToStr(Pid);
  if Ppid <> 0 then
    Details := Details + ', ppid=' + IntToStr(Ppid);
  if ProcName <> '' then
    Details := Details + ', name=' + StringX.PythonReprStr(ProcName);
  if Self is EPsTimeoutExpired then
    if EPsTimeoutExpired(Self).Seconds <> 0 then
      Details := Details + ', seconds=' +
        Json.PythonFloatRepr(EPsTimeoutExpired(Self).Seconds);
  if Msg <> '' then
    Details := Details + ', msg=' + StringX.PythonReprStr(Msg);
  if Copy(Details, 1, 2) = ', ' then
    Delete(Details, 1, 2);
  Result := 'psutil.' + PyName + '(' + Details + ')';
end;

function EPsError.PyName: string;
begin
  Result := 'Error';
end;

constructor EPsNoSuchProcess.Create(APid: Int64; const AName, AMsg: string);
begin
  inherited Create('');
  HasPid := APid >= 0;
  Pid := APid;
  ProcName := AName;
  Msg := AMsg;
  if Msg = '' then
    Msg := 'process no longer exists';
  Rebuild;
end;

function EPsNoSuchProcess.PyName: string;
begin
  Result := 'NoSuchProcess';
end;

constructor EPsZombieProcess.Create(APid: Int64; const AName: string;
  APpid: Int64; const AMsg: string);
begin
  inherited Create(APid, AName, AMsg);
  Ppid := APpid;
  if AMsg = '' then
    Msg := 'PID still exists but it''s a zombie';
  Rebuild;
end;

function EPsZombieProcess.PyName: string;
begin
  Result := 'ZombieProcess';
end;

constructor EPsAccessDenied.Create(APid: Int64; const AName, AMsg: string);
begin
  inherited Create('');
  HasPid := APid >= 0;
  Pid := APid;
  ProcName := AName;
  Msg := AMsg;
  Rebuild;
end;

function EPsAccessDenied.PyName: string;
begin
  Result := 'AccessDenied';
end;

constructor EPsTimeoutExpired.Create(const ASeconds: Double; APid: Int64;
  const AName: string);
begin
  inherited Create('');
  Seconds := ASeconds;
  HasPid := APid >= 0;
  Pid := APid;
  ProcName := AName;
  Msg := 'timeout after ' + Json.PythonFloatRepr(ASeconds) + ' seconds';
  Rebuild;
end;

function EPsTimeoutExpired.Repr: string;
begin
  Result := inherited Repr;
end;

function EPsTimeoutExpired.PyName: string;
begin
  Result := 'TimeoutExpired';
end;

function PsNotImplemented(const What: string): EPyNotImplementedError;
begin
  Result := EPyNotImplementedError.Create('psutil: ' + What +
    ' is not available on this system');
end;

{ ---- helpers ---- }

function TPsCpuTimes.Sum: Double;
begin
  Result := User + Nice + System + Idle + Iowait + Irq + Softirq + Steal +
    Guest + GuestNice + Interrupt + Dpc;
end;

function RoundTo(const X: Double; Digits: Integer): Double;
var
  Code: Integer;
begin
  Val(FormatX.FormatPercent('%.' + IntToStr(Digits) + 'f',
    [FormatX.FmtFloat(X)]), Result, Code);
  if Code <> 0 then
    Result := X;
end;

function UsagePercent(const Used, Total: Double): Double;
begin
  if Total = 0 then
    Exit(0);
  Result := RoundTo(Used / Total * 100, 1);
end;

function ConvertDosPath(const S: string; Query: TPsDriveQuery): string;
var
  Parts: TStringArray;

  { '\'.join(parts[First:Last]) }
  function Joined(First, Last: Integer): string;
  var
    I: Integer;
  begin
    Result := '';
    for I := First to Min(Last, Length(Parts)) - 1 do
    begin
      if I > First then
        Result := Result + '\';
      Result := Result + Parts[I];
    end;
  end;

var
  RawDrive, Letter: string;
begin
  { UNC path (e.g. \\server\share) }
  if Copy(S, 1, 2) = '\\' then
    Exit(S);
  Parts := S.Split(['\']);
  RawDrive := Joined(0, 3);
  if (RawDrive = '\??\UNC') or (RawDrive = '\Device\Mup') then
  begin
    RawDrive := Joined(0, 5);
    Letter := '\\' + Joined(3, 5);
  end
  else if Copy(RawDrive, 1, 4) = '\??\' then
    Letter := Parts[2]
  else
    Letter := Query(RawDrive);
  Result := Letter + Copy(S, Length(RawDrive) + 1, MaxInt);
end;

function ParseEnvironBlock(const Data: string; Upper: Boolean): TPsEnviron;
var
  P, Next, Equal, I, N: Integer;
  Key: string;
begin
  Result := nil;
  N := 0;
  P := 1;
  while True do
  begin
    Next := P;
    while (Next <= Length(Data)) and (Data[Next] <> #0) do
      Inc(Next);
    { nul byte at the beginning or double nul byte means finish }
    if (Next <= P) or (Next > Length(Data)) then
      Break;
    { there might not be an equals sign }
    Equal := P;
    while (Equal < Next) and (Data[Equal] <> '=') do
      Inc(Equal);
    if (Equal > P) and (Equal < Next) then
    begin
      Key := Copy(Data, P, Equal - P);
      { Windows expects environment variables to be uppercase only }
      if Upper then
        Key := PyStr.Upper(Key);
      I := 0;
      while (I < N) and (Result[I].Name <> Key) do
        Inc(I);
      if I = N then
      begin
        Inc(N);
        SetLength(Result, N);
        Result[I].Name := Key;
      end;
      Result[I].Value := Copy(Data, Equal + 1, Next - Equal - 1);
    end;
    P := Next + 1;
  end;
end;

function ConnKind(const Kind: string; out Inet4, Inet6, Unix_, Stream,
  Dgram: Boolean): Boolean;
begin
  Result := True;
  Inet4 := False;
  Inet6 := False;
  Unix_ := False;
  Stream := False;
  Dgram := False;
  case Kind of
    'all', 'tcp', 'udp', 'inet':
      begin
        Inet4 := True;
        Inet6 := True;
      end;
    'tcp4', 'udp4', 'inet4': Inet4 := True;
    'tcp6', 'udp6', 'inet6': Inet6 := True;
    'unix': Unix_ := True;
  else
    Exit(False);
  end;
  Unix_ := (Kind = 'all') or (Kind = 'unix');
  Stream := Copy(Kind, 1, 3) <> 'udp';
  Dgram := Copy(Kind, 1, 3) <> 'tcp';
end;

function SameConnection(const A, B: TPsConnection): Boolean;
begin
  Result := (A.Fd = B.Fd) and (A.Family = B.Family) and (A.Kind = B.Kind) and
    (A.Pid = B.Pid) and (A.LAddr.Port = B.LAddr.Port) and
    (A.RAddr.Port = B.RAddr.Port) and (A.Status = B.Status) and
    (A.LAddr.Ip = B.LAddr.Ip) and (A.RAddr.Ip = B.RAddr.Ip);
end;

procedure AddConnection(var List: TPsConnectionArray;
  const Item: TPsConnection);
var
  I: Integer;
begin
  for I := 0 to High(List) do
    if SameConnection(List[I], Item) then
      Exit;
  SetLength(List, Length(List) + 1);
  List[High(List)] := Item;
end;

{ ---- TPsWrapNumbers ---- }

function FindCounters(const List: TPsCountersArray;
  const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(List) do
    if List[I].Name = Name then
      Exit(I);
end;

function TPsWrapNumbers.Run(const Input: TPsCountersArray): TPsCountersArray;
var
  I, K, Old: Integer;
  Kept: TPsCountersArray;
begin
  Result := nil;
  SetLength(Result, Length(Input));
  Kept := nil;
  SetLength(Kept, Length(Input));
  for I := 0 to High(Input) do
  begin
    Result[I].Name := Input[I].Name;
    Result[I].Values := Copy(Input[I].Values);
    Kept[I].Name := Input[I].Name;
    SetLength(Kept[I].Values, Length(Input[I].Values));
    { a key that is gone takes its reminders with it }
    Old := -1;
    if FHasOld then
      Old := FindCounters(FOld, Input[I].Name);
    if Old < 0 then
      Continue;
    for K := 0 to High(Input[I].Values) do
    begin
      Kept[I].Values[K] := FReminders[Old].Values[K];
      { it wrapped! }
      if Input[I].Values[K] < FOld[Old].Values[K] then
        Inc(Kept[I].Values[K], FOld[Old].Values[K]);
      Result[I].Values[K] := Input[I].Values[K] + Kept[I].Values[K];
    end;
  end;
  FOld := nil;
  SetLength(FOld, Length(Input));
  for I := 0 to High(Input) do
  begin
    FOld[I].Name := Input[I].Name;
    FOld[I].Values := Copy(Input[I].Values);
  end;
  FReminders := Kept;
  FHasOld := True;
end;

procedure TPsWrapNumbers.CacheClear;
begin
  FHasOld := False;
  FOld := nil;
  FReminders := nil;
end;

{ the results of these are never set }
{$PUSH}{$WARN 5033 OFF}

{ ---- TPsProcessPart ---- }

constructor TPsProcessPart.Create(APid: Int64);
begin
  inherited Create;
  FPid := APid;
end;

procedure TPsProcessPart.OneshotEnter;
begin
end;

procedure TPsProcessPart.OneshotExit;
begin
end;

function TPsProcessPart.Identity: Double;
begin
  raise PsNotImplemented('Identity');
end;

function TPsProcessPart.Name: string;
begin
  raise PsNotImplemented('Name');
end;

function TPsProcessPart.Exe: string;
begin
  raise PsNotImplemented('Exe');
end;

function TPsProcessPart.CmdLine: TStringArray;
begin
  raise PsNotImplemented('CmdLine');
end;

function TPsProcessPart.Environ: TPsEnviron;
begin
  raise PsNotImplemented('Environ');
end;

function TPsProcessPart.Terminal: string;
begin
  raise PsNotImplemented('Terminal');
end;

function TPsProcessPart.Username: string;
begin
  raise PsNotImplemented('Username');
end;

function TPsProcessPart.IoCounters: TPsIo;
begin
  raise PsNotImplemented('IoCounters');
end;

function TPsProcessPart.CpuTimes: TPsProcCpuTimes;
begin
  raise PsNotImplemented('CpuTimes');
end;

function TPsProcessPart.CpuNum: Integer;
begin
  raise PsNotImplemented('CpuNum');
end;

function TPsProcessPart.Wait(const Timeout: Double; HasTimeout: Boolean; out
  ExitCode: Int64): Boolean;
begin
  raise PsNotImplemented('Wait');
end;

function TPsProcessPart.CreateTime: Double;
begin
  raise PsNotImplemented('CreateTime');
end;

function TPsProcessPart.MemoryInfo: TPsMemory;
begin
  raise PsNotImplemented('MemoryInfo');
end;

function TPsProcessPart.MemoryFullInfo: TPsMemory;
begin
  raise PsNotImplemented('MemoryFullInfo');
end;

function TPsProcessPart.MemoryMaps: TPsMemoryMapArray;
begin
  raise PsNotImplemented('MemoryMaps');
end;

function TPsProcessPart.Cwd: string;
begin
  raise PsNotImplemented('Cwd');
end;

function TPsProcessPart.NumCtxSwitches: TPsCtxSwitches;
begin
  raise PsNotImplemented('NumCtxSwitches');
end;

function TPsProcessPart.NumThreads: Integer;
begin
  raise PsNotImplemented('NumThreads');
end;

function TPsProcessPart.Threads: TPsThreadArray;
begin
  raise PsNotImplemented('Threads');
end;

function TPsProcessPart.NiceGet: Integer;
begin
  raise PsNotImplemented('NiceGet');
end;

procedure TPsProcessPart.NiceSet(Value: Integer);
begin
  raise PsNotImplemented('NiceSet');
end;

function TPsProcessPart.IoNiceGet: TPsIoNice;
begin
  raise PsNotImplemented('IoNiceGet');
end;

procedure TPsProcessPart.IoNiceSet(IoClass, Value: Integer);
begin
  raise PsNotImplemented('IoNiceSet');
end;

procedure TPsProcessPart.RLimitGet(Resource: Integer; out Soft, Hard: Int64);
begin
  raise PsNotImplemented('RLimitGet');
end;

procedure TPsProcessPart.RLimitSet(Resource: Integer; Soft, Hard: Int64);
begin
  raise PsNotImplemented('RLimitSet');
end;

function TPsProcessPart.CpuAffinityGet: TIntArray;
begin
  raise PsNotImplemented('CpuAffinityGet');
end;

procedure TPsProcessPart.CpuAffinitySet(const Cpus: TIntArray);
begin
  raise PsNotImplemented('CpuAffinitySet');
end;

function TPsProcessPart.EligibleCpus: TIntArray;
begin
  raise PsNotImplemented('EligibleCpus');
end;

function TPsProcessPart.Status: string;
begin
  raise PsNotImplemented('Status');
end;

function TPsProcessPart.OpenFiles: TPsOpenFileArray;
begin
  raise PsNotImplemented('OpenFiles');
end;

function TPsProcessPart.NetConnections(const Kind: string):
  TPsConnectionArray;
begin
  raise PsNotImplemented('NetConnections');
end;

function TPsProcessPart.NumFds: Integer;
begin
  raise PsNotImplemented('NumFds');
end;

function TPsProcessPart.NumHandles: Integer;
begin
  raise PsNotImplemented('NumHandles');
end;

function TPsProcessPart.Ppid: Int64;
begin
  raise PsNotImplemented('Ppid');
end;

function TPsProcessPart.Uids: TPsIds;
begin
  raise PsNotImplemented('Uids');
end;

function TPsProcessPart.Gids: TPsIds;
begin
  raise PsNotImplemented('Gids');
end;

procedure TPsProcessPart.SendSignal(Sig: Integer);
begin
  raise PsNotImplemented('SendSignal');
end;

procedure TPsProcessPart.Suspend;
begin
  raise PsNotImplemented('Suspend');
end;

procedure TPsProcessPart.Resume;
begin
  raise PsNotImplemented('Resume');
end;

procedure TPsProcessPart.Terminate;
begin
  raise PsNotImplemented('Terminate');
end;

procedure TPsProcessPart.Kill;
begin
  raise PsNotImplemented('Kill');
end;

{ ---- TPsPlatform ---- }

function TPsPlatform.NewProcess(APid: Int64): TPsProcessPart;
begin
  raise PsNotImplemented('NewProcess');
end;

function TPsPlatform.Pids: TInt64Array;
begin
  raise PsNotImplemented('Pids');
end;

function TPsPlatform.PidExists(APid: Int64): Boolean;
begin
  raise PsNotImplemented('PidExists');
end;

function TPsPlatform.PpidMap: TPsPidPairArray;
begin
  raise PsNotImplemented('PpidMap');
end;

function TPsPlatform.VirtualMemory: TPsVirtualMemory;
begin
  raise PsNotImplemented('VirtualMemory');
end;

function TPsPlatform.SwapMemory: TPsSwapMemory;
begin
  raise PsNotImplemented('SwapMemory');
end;

function TPsPlatform.CpuTimes: TPsCpuTimes;
begin
  raise PsNotImplemented('CpuTimes');
end;

function TPsPlatform.PerCpuTimes: TPsCpuTimesArray;
begin
  raise PsNotImplemented('PerCpuTimes');
end;

function TPsPlatform.CpuCountLogical: Integer;
begin
  raise PsNotImplemented('CpuCountLogical');
end;

function TPsPlatform.CpuCountCores: Integer;
begin
  raise PsNotImplemented('CpuCountCores');
end;

function TPsPlatform.CpuStats: TPsCpuStats;
begin
  raise PsNotImplemented('CpuStats');
end;

function TPsPlatform.CpuFreq: TPsCpuFreqArray;
begin
  raise PsNotImplemented('CpuFreq');
end;

procedure TPsPlatform.GetLoadAvg(out Load1, Load5, Load15: Double);
begin
  raise PsNotImplemented('GetLoadAvg');
end;

function TPsPlatform.DiskUsage(const Path: string): TPsDiskUsage;
begin
  raise PsNotImplemented('DiskUsage');
end;

function TPsPlatform.DiskPartitions(All: Boolean): TPsDiskPartArray;
begin
  raise PsNotImplemented('DiskPartitions');
end;

function TPsPlatform.DiskIoCounters(PerDisk: Boolean): TPsCountersArray;
begin
  raise PsNotImplemented('DiskIoCounters');
end;

function TPsPlatform.NetIoCounters: TPsCountersArray;
begin
  raise PsNotImplemented('NetIoCounters');
end;

function TPsPlatform.NetConnections(const Kind: string): TPsConnectionArray;
begin
  raise PsNotImplemented('NetConnections');
end;

function TPsPlatform.NetIfAddrs: TPsNicAddrArray;
begin
  raise PsNotImplemented('NetIfAddrs');
end;

function TPsPlatform.NetIfStats: TPsNicStatsArray;
begin
  raise PsNotImplemented('NetIfStats');
end;

function TPsPlatform.SensorsTemperatures: TPsTemperatureArray;
begin
  raise PsNotImplemented('SensorsTemperatures');
end;

function TPsPlatform.SensorsFans: TPsFanArray;
begin
  raise PsNotImplemented('SensorsFans');
end;

function TPsPlatform.SensorsBattery(out Battery: TPsBattery): Boolean;
begin
  raise PsNotImplemented('SensorsBattery');
end;

function TPsPlatform.BootTime: Double;
begin
  raise PsNotImplemented('BootTime');
end;

function TPsPlatform.Users: TPsUserArray;
begin
  raise PsNotImplemented('Users');
end;
{$POP}

end.
