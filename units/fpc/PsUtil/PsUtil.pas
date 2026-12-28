unit PsUtil;

{ PsUtil - what the computer is doing: its processes, processors, memory,
  disks, network, sensors and users, on Linux and Windows.

    uses PsUtil, PsTypes;

    WriteLn(PsUtil.CpuPercent(1.0):0:1, ' %');
    WriteLn(PsUtil.VirtualMemory.Available div 1048576, ' MB free');

    P := TPsProcess.Create(Pid);
    try
      WriteLn(P.Name, ' ', P.MemoryInfo.Rss, ' ', P.Status);
      P.Terminate;
      if not P.Wait(Code, 3) then ...
    except
      on E: EPsNoSuchProcess do ...
      on E: EPsAccessDenied do ...
    end;

  Translated from psutil 7.2.2: __init__.py (BSD-3-Clause; see NOTICE.md and
  LICENSE-psutil.txt). The results, the constants and the errors are in the
  unit PsTypes, the part for Linux is in PsLinux and the one for Windows in
  PsWindows.

  What there is: all functions of the module, and all methods of Process,
  under the names of psutil without the underscores. TPsProcess is Process.

  Adaptations:
    - TPsProcess and TPsProcessList belong to the caller. Parent gives nil in
      place of None.
    - process_iter is the class TPsProcessIter. Refresh looks for the
      processes that are there now, and keeps the objects of those that it
      had before, so that TPsProcess.CpuPercent can compare. The list owns
      the processes.
    - oneshot is the pair OneshotEnter and OneshotExit.
    - A process that is no longer there has the error EPsNoSuchProcess, as in
      psutil. The base of the errors is EPsError.
    - interval=None is 0 in CpuPercent and CpuTimesPercent. A wait without an
      end is the overload without Timeout.
    - The result of Wait says if the exit code is known; False is None. After
      a signal the code is negative.
    - The counters of all disks or cards together are DiskIoTotal and
      NetIoTotal, and False is None.
    - The dictionaries of net_if_addrs and the sensors are lists, whose items
      have the name of the card or the chip. Items of the same name are next
      to each other.

  Left out:
    - macOS, the BSD systems, Solaris and AIX. There every function raises
      EPyNotImplementedError.
    - as_dict, and the attributes info of process_iter: the methods are typed
      here.
    - Popen: create a Subprocess.TPopen, and a TPsProcess with its Pid.
    - heap_info and heap_trim tell about the memory of the C library, which a
      Pascal program does not use; see GetHeapStatus.
    - Process.connections, the old name of NetConnections.

  On Windows CpuTimes.Iowait and so on are 0, and what only the other system
  has raises EPyNotImplementedError: Uids, Gids, Terminal, NumFds, CpuNum,
  RLimit, SensorsTemperatures and SensorsFans need Linux; NumHandles needs
  Windows. The services of Windows are in the unit PsWindows. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, fgl, PyTypes, PyErrors, PsTypes;

type
  TPsProcessList = class;

  { Represents an OS process with the given PID. If PID is omitted the current
    process is used. EPsNoSuchProcess is raised if the PID does not exist.

    Note that most of the methods of this class do not make sure that the PID
    of the process being queried has been reused. That means that you may end
    up retrieving information for another process. The only exceptions, which
    look before they act, are the methods that change something, and Parent,
    Children and Ppid.

    To prevent this problem for all other methods, use IsRunning before
    querying the process. }
  TPsProcess = class
  private
    FPid: Int64;
    FName, FExe: string;
    FHasExe: Boolean;
    FCreateTime: Double;
    FHasCreateTime, FGone, FPidReused, FHasIdent: Boolean;
    FIdent: Double;
    FPart: TPsProcessPart;
    FHasLast: Boolean;
    FLastSys: Double;
    FLastProc: TPsProcCpuTimes;
    FWaited, FHasExitCode: Boolean;
    FExitCode: Int64;
    FPpid: Int64;
    { what oneshot keeps }
    FOneshot: Integer;
    FHasTimes, FHasMemory, FHasPpid, FHasUids: Boolean;
    FTimes: TPsProcCpuTimes;
    FMemory: TPsMemory;
    FUids: TPsIds;
    procedure Init;
    procedure RaiseIfPidReused;
    procedure ForgetOneshot;
    function DoWait(out ExitCode: Int64; const Timeout: Double;
      HasTimeout: Boolean): Boolean;
    function DoCpuPercent(const Interval: Double): Double;
    procedure SetName(const Value: string);
  public
    constructor Create;
    constructor Create(APid: Int64);
    destructor Destroy; override;
    { __eq__: test for equality with another Process object based on PID and
      creation time }
    function Same(Other: TPsProcess): Boolean;
    { str(): psutil.Process(pid=1, name='init', status='sleeping', ...) }
    function ToString: ansistring; override;

    { Between the two calls, information that several methods need is read
      once, which makes the program faster }
    procedure OneshotEnter;
    procedure OneshotExit;

    { The parent, which the caller frees, or nil }
    function Parent: TPsProcess;
    { The parent, its parent and so on }
    function Parents: TPsProcessList;
    { The children of the process now; with Recursive also theirs }
    function Children(Recursive: Boolean = False): TPsProcessList;
    { Whether this process is running. It also checks if the PID has been
      reused by another process, in which case it is False. A zombie is
      running }
    function IsRunning: Boolean;

    function Ppid: Int64;
    { The name is extended to the one of the command line where the system
      shortens it to 15 characters }
    function Name: string;
    { The file of the program as an absolute path; '' when it is unknown }
    function Exe: string;
    function CmdLine: TStringArray;
    { One of the constants STATUS }
    function Status: string;
    { The name of the user; on Windows 'DOMAIN\name' }
    function Username: string;
    { Seconds since the epoch }
    function CreateTime: Double;
    function Cwd: string;
    function Environ: TPsEnviron;
    { The niceness on Linux; one of the constants PRIORITY_CLASS on Windows }
    function Nice: Integer; overload;
    procedure Nice(Value: Integer); overload;
    { The priority for the disks. On Windows IoClass is one of IOPRIO_HIGH and
      so on, and Value is not used }
    function IoNice: TPsIoNice; overload;
    procedure IoNice(IoClass: Integer; Value: Integer = 0); overload;
    procedure RLimit(Resource: Integer; out Soft, Hard: Int64); overload;
    procedure SetRLimit(Resource: Integer; Soft, Hard: Int64);
    { The processors that the process may use. An empty list sets all of
      them }
    function CpuAffinity: TIntArray; overload;
    procedure CpuAffinity(const Cpus: array of Integer); overload;
    { The processor that it is on }
    function CpuNum: Integer;
    { Linux }
    function Uids: TPsIds;
    function Gids: TPsIds;
    function Terminal: string;
    function NumFds: Integer;
    { Windows }
    function NumHandles: Integer;
    function IoCounters: TPsIo;
    function NumCtxSwitches: TPsCtxSwitches;
    function NumThreads: Integer;
    function Threads: TPsThreadArray;
    function CpuTimes: TPsProcCpuTimes;
    { The share of one processor, so it can be more than 100. With Interval 0
      it is since the last call, and 0.0 the first time }
    function CpuPercent(const Interval: Double = 0): Double;
    function MemoryInfo: TPsMemory;
    { With Uss, and on Linux Pss and Swap. It is slower, and it may need
      higher rights }
    function MemoryFullInfo: TPsMemory;
    { MemType is 'rss', 'vms', 'uss' or another field of the memory }
    function MemoryPercent(const MemType: string = 'rss'): Double;
    { The mapped files: one item for each path, or for each region }
    function MemoryMaps(Grouped: Boolean = True): TPsMemoryMapArray;
    function OpenFiles: TPsOpenFileArray;
    { Kind is 'inet', 'inet4', 'inet6', 'tcp', 'tcp4', 'tcp6', 'udp', 'udp4',
      'udp6', 'unix' or 'all' }
    function NetConnections(const Kind: string = 'inet'): TPsConnectionArray;

    { On Windows only the signals 15 (SIGTERM), CTRL_C_EVENT (0) and
      CTRL_BREAK_EVENT (1) }
    procedure SendSignal(Sig: Integer);
    procedure Suspend;
    procedure Resume;
    { On Windows Terminate is Kill }
    procedure Terminate;
    procedure Kill;
    { Waits for the end of the process. A negative Timeout is an error;
      EPsTimeoutExpired says that the time in seconds is over }
    function Wait(out ExitCode: Int64): Boolean; overload;
    function Wait(out ExitCode: Int64; const Timeout: Double): Boolean;
      overload;

    property Pid: Int64 read FPid;
    { set by Wait }
    property HasExitCode: Boolean read FHasExitCode;
    property ExitCode: Int64 read FExitCode;
    { the part of the system }
    property Part: TPsProcessPart read FPart;
  end;

  TPsProcessList = class(specialize TFPGObjectList<TPsProcess>)
  end;

  { process_iter }
  TPsProcessIter = class
  private
    FItems: TPsProcessList;
  public
    constructor Create;
    destructor Destroy; override;
    { Looks which processes there are. Items has them in the order of their
      PID; those that are gone are freed }
    procedure Refresh;
    property Items: TPsProcessList read FItems;
  end;

  { a process of WaitProcs is gone; see its ExitCode }
  TPsGoneProc = procedure(Proc: TPsProcess) of object;

{ ---- processes ---- }

{ The PIDs of all processes, sorted }
function Pids: TInt64Array;
function PidExists(Pid: Int64): Boolean;
{ Waits until all processes are gone, or the time is over. Gone and Alive are
  new lists which do not own the processes. A negative Timeout waits without
  an end }
procedure WaitProcs(Procs: TPsProcessList; const Timeout: Double;
  out Gone, Alive: TPsProcessList; Callback: TPsGoneProc = nil);

{ ---- processors ---- }

{ Without Logical only the cores; 0 when it is unknown }
function CpuCount(Logical: Boolean = True): Integer;
function CpuTimes: TPsCpuTimes;
function PerCpuTimes: TPsCpuTimesArray;
{ How busy the computer is in percent. With Interval 0 it is since the last
  call in the same thread, or the start of the program }
function CpuPercent(const Interval: Double = 0): Double;
function PerCpuPercent(const Interval: Double = 0): TDoubleArray;
{ The same for each of the times }
function CpuTimesPercent(const Interval: Double = 0): TPsCpuTimes;
function PerCpuTimesPercent(const Interval: Double = 0): TPsCpuTimesArray;
function CpuStats: TPsCpuStats;
{ The mean of all processors; False when it is unknown }
function CpuFreq(out Freq: TPsCpuFreq): Boolean;
function PerCpuFreq: TPsCpuFreqArray;
procedure GetLoadAvg(out Load1, Load5, Load15: Double);

{ ---- memory and disks ---- }

function VirtualMemory: TPsVirtualMemory;
function SwapMemory: TPsSwapMemory;
function DiskUsage(const Path: string): TPsDiskUsage;
{ Without All only the physical devices }
function DiskPartitions(All: Boolean = False): TPsDiskPartArray;
{ With NoWrap a counter that starts again at 0 in the system goes on rising
  here }
function DiskIoTotal(out Io: TPsDiskIo; NoWrap: Boolean = True): Boolean;
function DiskIoCounters(NoWrap: Boolean = True): TPsDiskIoArray;
procedure DiskIoCacheClear;

{ ---- the network ---- }

function NetIoTotal(out Io: TPsNetIo; NoWrap: Boolean = True): Boolean;
function NetIoCounters(NoWrap: Boolean = True): TPsNetIoArray;
procedure NetIoCacheClear;
{ The connections of all processes; see TPsProcess.NetConnections }
function NetConnections(const Kind: string = 'inet'): TPsConnectionArray;
{ psutil 7.2.2 works out the broadcast address on Windows, but does not put it
  into its result, and nor does this function }
function NetIfAddrs: TPsNicAddrArray;
function NetIfStats: TPsNicStatsArray;

{ ---- sensors, and the rest ---- }

function SensorsTemperatures(Fahrenheit: Boolean = False):
  TPsTemperatureArray;
function SensorsFans: TPsFanArray;
{ False without a battery }
function SensorsBattery(out Battery: TPsBattery): Boolean;
{ Seconds since the epoch }
function BootTime: Double;
function Users: TPsUserArray;

{ ---- for tests ---- }

{ What Cpu(Times)Percent makes of two states }
function PercentBetween(const T1, T2: TPsCpuTimes): Double;
function TimesPercentBetween(const T1, T2: TPsCpuTimes): TPsCpuTimes;

var
  { the part of this system }
  Computer: TPsPlatform;

implementation

uses
  {$IFDEF WINDOWS}PsWindows,{$ENDIF}
  {$IFDEF LINUX}PsLinux,{$ENDIF}
  StringX, Json, OsPath, Os, TimeX, SyncObjs;

type
  { what CpuPercent and CpuTimesPercent remember for each thread }
  TThreadTimes = record
    Thread: TThreadID;
    HasTotal, HasPerCpu: Boolean;
    Total: TPsCpuTimes;
    PerCpu: TPsCpuTimesArray;
  end;
  TThreadTimesArray = array of TThreadTimes;

var
  Lock: TCriticalSection;
  { of CpuPercent and of CpuTimesPercent }
  LastTimes: array[0..1] of TThreadTimesArray;
  DiskWrap, NetWrap: TPsWrapNumbers;
  TotalPhysical: Int64 = 0;

{ ---- TPsProcess ---- }

constructor TPsProcess.Create;
begin
  inherited Create;
  FPid := GetProcessID;
  Init;
end;

constructor TPsProcess.Create(APid: Int64);
begin
  inherited Create;
  { DOWNPORT: raise -> error code }
  if APid < 0 then
    raise EPyValueError.Create('pid must be a positive integer (got ' +
      IntToStr(APid) + ')');
  FPid := APid;
  if APid > {$IFDEF WINDOWS}High(LongWord){$ELSE}High(LongInt){$ENDIF} then
    raise EPsNoSuchProcess.Create(APid, '', 'process PID out of range');
  Init;
end;

procedure TPsProcess.Init;
begin
  FPart := Computer.NewProcess(FPid);
  try
    { What makes the process unique, with its PID: its creation time }
    FIdent := FPart.Identity;
    FHasIdent := True;
    {$IFDEF WINDOWS}
    FCreateTime := FIdent;
    FHasCreateTime := True;
    {$ENDIF}
  except
    { We should never get here as AFAIK we're able to get process creation time
      on all platforms even as a limited user. }
    on E: EPsAccessDenied do ;
    { Zombies can still be queried by this class (although not always) and
      pids() return them so just go on. }
    on E: EPsZombieProcess do ;
    on E: EPsNoSuchProcess do
      { DOWNPORT: raise -> error code }
      raise EPsNoSuchProcess.Create(FPid, '', 'process PID not found');
  end;
end;

destructor TPsProcess.Destroy;
begin
  FPart.Free;
  inherited Destroy;
end;

function TPsProcess.Same(Other: TPsProcess): Boolean;
begin
  Result := (Other <> nil) and (FPid = Other.FPid) and
    (FHasIdent = Other.FHasIdent) and
    (not FHasIdent or (FIdent = Other.FIdent));
end;

procedure TPsProcess.SetName(const Value: string);
begin
  FName := Value;
  FPart.ProcName := Value;
end;

{ Raises NoSuchProcess in case process PID has been reused. }
procedure TPsProcess.RaiseIfPidReused;
begin
  if FPidReused or (not IsRunning and FPidReused) then
    { We may directly raise NSP in here already if PID is just not running,
      but I prefer NSP to be raised naturally by the actual Process API call.
      This way unit tests will tell us if the API is broken (aka don't raise
      NSP when it should). We also remain consistent with all other "get" APIs
      which don't use _raise_if_pid_reused().
      DOWNPORT: raise -> error code }
    raise EPsNoSuchProcess.Create(FPid, FName,
      'process no longer exists and its PID has been reused');
end;

function TPsProcess.ToString: ansistring;
var
  Info, AStatus, AName: string;
  Seconds: Int64;
begin
  AName := FName;
  AStatus := '';
  OneshotEnter;
  try
    if FPidReused then
      AStatus := 'terminated + PID reused'
    else
      try
        AName := Name;
        AStatus := Status;
      except
        on E: EPsZombieProcess do
          AStatus := 'zombie';
        on E: EPsNoSuchProcess do
          AStatus := 'terminated';
        on E: EPsAccessDenied do ;
      end;
  finally
    OneshotExit;
  end;
  Info := 'pid=' + IntToStr(FPid);
  if AName <> '' then
    Info := Info + ', name=' + StringX.PythonReprStr(AName);
  if AStatus <> '' then
    Info := Info + ', status=' + StringX.PythonReprStr(AStatus);
  if FHasExitCode then
    Info := Info + ', exitcode=' + IntToStr(FExitCode);
  if FHasCreateTime then
  begin
    Seconds := Trunc(TimeX.PyTime - FCreateTime);
    if Seconds < 60 * 60 * 24 then
      AName := '%H:%M:%S'
    else
      AName := '%Y-%m-%d %H:%M:%S';
    Info := Info + ', started=' + StringX.PythonReprStr(
      TimeX.StrFTime(AName, TimeX.LocalTime(FCreateTime)));
  end;
  Result := 'psutil.Process(' + Info + ')';
end;

procedure TPsProcess.ForgetOneshot;
begin
  FHasTimes := False;
  FHasMemory := False;
  FHasPpid := False;
  FHasUids := False;
end;

{ Utility context manager which considerably speeds up the retrieval of
  multiple process information at the same time.

  Internally different process info (e.g. name, ppid, uids, gids, ...) may be
  fetched by using the same routine, but only one information is returned and
  the others are discarded. When using this context manager the internal
  routine is executed once (in the example below on name()) and the other info
  are cached. }
procedure TPsProcess.OneshotEnter;
begin
  Inc(FOneshot);
  { NOOP: this covers the use case where the user enters the context twice }
  if FOneshot > 1 then
    Exit;
  ForgetOneshot;
  FPart.OneshotEnter;
end;

procedure TPsProcess.OneshotExit;
begin
  Dec(FOneshot);
  if FOneshot > 0 then
    Exit;
  FOneshot := 0;
  ForgetOneshot;
  FPart.OneshotExit;
end;

{ Return the parent process as a Process object pre-emptively checking whether
  PID has been reused. If no parent is known return None. }
function TPsProcess.Parent: TPsProcess;
var
  All: TInt64Array;
  Up: Int64;
  Myself: TPsProcess;
  Started: Double;
begin
  Result := nil;
  All := PsUtil.Pids;
  if (All <> nil) and (FPid = All[0]) then
    Exit;
  Up := Ppid;
  { Get a fresh (non-cached) ctime in case the system clock was updated.
    TODO: use a monotonic ctime on platforms where it's supported. }
  Myself := TPsProcess.Create(FPid);
  try
    Started := Myself.CreateTime;
  finally
    Myself.Free;
  end;
  try
    Result := TPsProcess.Create(Up);
    { ...else ppid has been reused by another process }
    if Result.CreateTime > Started then
      FreeAndNil(Result);
  except
    on E: EPsNoSuchProcess do
      FreeAndNil(Result);
    else
    begin
      FreeAndNil(Result);
      raise;
    end;
  end;
end;

function TPsProcess.Parents: TPsProcessList;
var
  P: TPsProcess;
begin
  Result := TPsProcessList.Create(True);
  try
    P := Parent;
    while P <> nil do
    begin
      Result.Add(P);
      P := P.Parent;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TPsProcess.IsRunning: Boolean;
var
  Now_: TPsProcess;
begin
  if FGone or FPidReused then
    Exit(False);
  try
    { Checking if PID is alive is not enough as the PID might have been reused
      by another process: we also want to verify process identity. Process
      identity / uniqueness over time is guaranteed by (PID + creation time)
      and that is verified in Same. }
    Now_ := TPsProcess.Create(FPid);
    try
      FPidReused := not Same(Now_);
    finally
      Now_.Free;
    end;
    if FPidReused then
      FGone := True;
    Result := not FPidReused;
  except
    on E: EPsZombieProcess do
      { We should never get here as it's already handled in Process.__init__;
        here just for extra safety. }
      Result := True;
    on E: EPsNoSuchProcess do
    begin
      FGone := True;
      Result := False;
    end;
  end;
end;

{ The process parent PID. On Windows the return value is cached after first
  call. }
function TPsProcess.Ppid: Int64;
begin
  if FHasPpid and (FOneshot > 0) then
    Exit(FPpid);
  { On POSIX we don't want to cache the ppid as it may unexpectedly change to 1
    (init) in case this process turns into a zombie:
    https://github.com/giampaolo/psutil/issues/321
    http://stackoverflow.com/questions/356722/ }
  { XXX should we check creation time here rather than in Process.parent()? }
  RaiseIfPidReused;
  {$IFDEF WINDOWS}
  if FPpid <> 0 then
    Exit(FPpid);
  {$ENDIF}
  FPpid := FPart.Ppid;
  FHasPpid := True;
  Result := FPpid;
end;

function TPsProcess.Name: string;
var
  Args: TStringArray;
  Longer: string;
begin
  { Process name is only cached on Windows as on POSIX it may change, see:
    https://github.com/giampaolo/psutil/issues/692 }
  {$IFDEF WINDOWS}
  if FName <> '' then
    Exit(FName);
  {$ENDIF}
  Result := FPart.Name;
  {$IFNDEF WINDOWS}
  if Length(Result) >= 15 then
    { On UNIX the name is truncated to the first 15 characters. If it matches
      the first part of the cmdline we return that one instead because it's
      usually more explicative. Examples are "gnome-keyring-d" vs.
      "gnome-keyring-daemon". }
    try
      Args := CmdLine;
      if Args <> nil then
      begin
        Longer := Copy(Args[0], LastDelimiter('/', Args[0]) + 1, MaxInt);
        if Copy(Longer, 1, Length(Result)) = Result then
          Result := Longer;
      end;
    except
      { Just pass and return the truncated name: it's better than nothing.
        Note: there are actual cases where a zombie process can return a name()
        but not a cmdline(), see:
        https://github.com/giampaolo/psutil/issues/2239 }
      on E: EPsAccessDenied do ;
      on E: EPsZombieProcess do ;
    end;
  {$ENDIF}
  SetName(Result);
end;

{ The process executable as an absolute path. May also be an empty string. The
  return value is cached after first call. }
function TPsProcess.Exe: string;

  { try to guess exe from cmdline[0] in absence of a native exe
    representation }
  function Guess(out Found: string): Boolean;
  var
    Args: TStringArray;
  begin
    Found := '';
    Args := CmdLine;
    if Args <> nil then
      { Attempt to guess only in case of an absolute path. It is not safe
        otherwise as the process might have changed cwd. }
      if OsPath.HostPathLib.IsAbs(Args[0]) and FileExists(Args[0]) and
        Os.OsAccess(Args[0], Os.X_OK) then
        Found := Args[0];
    Result := Found <> '';
  end;

var
  Denied: Boolean;
  Found: string;
begin
  if FHasExe then
    Exit(FExe);
  Result := '';
  Denied := False;
  try
    Result := FPart.Exe;
  except
    on E: EPsAccessDenied do
      Denied := True;
  end;
  if Denied then
  begin
    if Guess(Found) then
      Exit(Found);
    { DOWNPORT: raise -> error code }
    raise EPsAccessDenied.Create(FPid, FName);
  end;
  if Result = '' then
    { underlying implementation can legitimately return an empty string; if
      that's the case we don't want to raise AD while guessing from the
      cmdline }
    try
      Guess(Result);
    except
      on E: EPsAccessDenied do ;
    end;
  FExe := Result;
  FHasExe := True;
end;

function TPsProcess.CmdLine: TStringArray;
begin
  Result := FPart.CmdLine;
end;

function TPsProcess.Status: string;
begin
  try
    Result := FPart.Status;
  except
    on E: EPsZombieProcess do
      Result := STATUS_ZOMBIE;
  end;
end;

function TPsProcess.Username: string;
begin
  Result := FPart.Username;
end;

{ The return value is cached after first call. }
function TPsProcess.CreateTime: Double;
begin
  if not FHasCreateTime then
  begin
    FCreateTime := FPart.CreateTime;
    FHasCreateTime := True;
  end;
  Result := FCreateTime;
end;

function TPsProcess.Cwd: string;
begin
  Result := FPart.Cwd;
end;

function TPsProcess.Environ: TPsEnviron;
begin
  Result := FPart.Environ;
end;

function TPsProcess.Nice: Integer;
begin
  Result := FPart.NiceGet;
end;

procedure TPsProcess.Nice(Value: Integer);
begin
  RaiseIfPidReused;
  FPart.NiceSet(Value);
end;

function TPsProcess.IoNice: TPsIoNice;
begin
  Result := FPart.IoNiceGet;
end;

procedure TPsProcess.IoNice(IoClass, Value: Integer);
begin
  RaiseIfPidReused;
  FPart.IoNiceSet(IoClass, Value);
end;

procedure TPsProcess.RLimit(Resource: Integer; out Soft, Hard: Int64);
begin
  FPart.RLimitGet(Resource, Soft, Hard);
end;

procedure TPsProcess.SetRLimit(Resource: Integer; Soft, Hard: Int64);
begin
  RaiseIfPidReused;
  FPart.RLimitSet(Resource, Soft, Hard);
end;

{ sorted(set(Cpus)) }
function SortedOnce(const Cpus: array of Integer): TIntArray;
var
  I, K, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Cpus));
  N := 0;
  for I := 0 to High(Cpus) do
  begin
    K := N;
    while (K > 0) and (Result[K - 1] > Cpus[I]) do
      Dec(K);
    if (K > 0) and (Result[K - 1] = Cpus[I]) then
      Continue;
    if N > K then
      Move(Result[K], Result[K + 1], (N - K) * SizeOf(Integer));
    Result[K] := Cpus[I];
    Inc(N);
  end;
  SetLength(Result, N);
end;

function TPsProcess.CpuAffinity: TIntArray;
begin
  Result := SortedOnce(FPart.CpuAffinityGet);
end;

procedure TPsProcess.CpuAffinity(const Cpus: array of Integer);
begin
  RaiseIfPidReused;
  if Length(Cpus) = 0 then
    FPart.CpuAffinitySet(FPart.EligibleCpus)
  else
    FPart.CpuAffinitySet(SortedOnce(Cpus));
end;

function TPsProcess.CpuNum: Integer;
begin
  Result := FPart.CpuNum;
end;

function TPsProcess.Uids: TPsIds;
begin
  if not (FHasUids and (FOneshot > 0)) then
  begin
    FUids := FPart.Uids;
    FHasUids := True;
  end;
  Result := FUids;
end;

function TPsProcess.Gids: TPsIds;
begin
  Result := FPart.Gids;
end;

function TPsProcess.Terminal: string;
begin
  Result := FPart.Terminal;
end;

function TPsProcess.NumFds: Integer;
begin
  Result := FPart.NumFds;
end;

function TPsProcess.NumHandles: Integer;
begin
  Result := FPart.NumHandles;
end;

function TPsProcess.IoCounters: TPsIo;
begin
  Result := FPart.IoCounters;
end;

function TPsProcess.NumCtxSwitches: TPsCtxSwitches;
begin
  Result := FPart.NumCtxSwitches;
end;

function TPsProcess.NumThreads: Integer;
begin
  Result := FPart.NumThreads;
end;

function TPsProcess.Threads: TPsThreadArray;
begin
  Result := FPart.Threads;
end;

{ Return the children of this process as a list of Process instances,
  pre-emptively checking whether PID has been reused. If *recursive* is True
  return all the parent descendants. Example (A == this process):

   A ---+
        |
        +--- B (child) ---+
        |                 |
        |                 +--- X (grandchild) ---+
        |                                        |
        |                                        +--- Y (great grandchild)
        +--- C (child)
        +--- D (child)

  Note that in the example above if process X disappears process Y won't be
  listed as the reference to process A is lost. }
function TPsProcess.Children(Recursive: Boolean): TPsProcessList;
var
  Map: TPsPidPairArray;
  Myself, Child: TPsProcess;
  Started: Double;
  Stack: TInt64Array;
  Seen: array of Boolean;
  I, Depth, S: Integer;
  Up: Int64;
begin
  RaiseIfPidReused;
  Map := Computer.PpidMap;
  { Get a fresh (non-cached) ctime in case the system clock was updated.
    TODO: use a monotonic ctime on platforms where it's supported. }
  Myself := TPsProcess.Create(FPid);
  try
    Started := Myself.CreateTime;
  finally
    Myself.Free;
  end;
  Result := TPsProcessList.Create(True);
  try
    { Construct a dict where key is the parent and the values are the children;
      here it is a look through all pairs, with a mark for each that was
      seen. Since pids can be reused, a child may be its own parent
      (Windows). }
    Seen := nil;
    SetLength(Seen, Length(Map));
    Stack := nil;
    SetLength(Stack, Length(Map) + 1);
    Stack[0] := FPid;
    Depth := 1;
    while Depth > 0 do
    begin
      Dec(Depth);
      Up := Stack[Depth];
      for I := 0 to High(Map) do
        if (Map[I].Ppid = Up) and not Seen[I] then
        begin
          Seen[I] := True;
          Child := nil;
          try
            Child := TPsProcess.Create(Map[I].Pid);
            { if child happens to be older than its parent (self) it means
              child's PID has been reused }
            if Started <= Child.CreateTime then
            begin
              S := Result.Add(Child);
              Child := nil;
              if Recursive then
              begin
                Stack[Depth] := Result[S].Pid;
                Inc(Depth);
              end;
            end;
          except
            on E: EPsNoSuchProcess do ;
          end;
          Child.Free;
        end;
      if not Recursive then
        Break;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TPsProcess.DoCpuPercent(const Interval: Double): Double;
var
  St1, St2, DeltaProc, DeltaTime: Double;
  Pt1, Pt2: TPsProcCpuTimes;
  Cpus: Integer;
begin
  Cpus := PsUtil.CpuCount;
  if Cpus = 0 then
    Cpus := 1;
  if Interval > 0 then
  begin
    St1 := TimeX.Monotonic * Cpus;
    Pt1 := FPart.CpuTimes;
    TimeX.PySleep(Interval);
    St2 := TimeX.Monotonic * Cpus;
    Pt2 := FPart.CpuTimes;
  end
  else
  begin
    St1 := FLastSys;
    Pt1 := FLastProc;
    St2 := TimeX.Monotonic * Cpus;
    Pt2 := FPart.CpuTimes;
    if not FHasLast then
    begin
      FLastSys := St2;
      FLastProc := Pt2;
      FHasLast := True;
      Exit(0);
    end;
  end;
  DeltaProc := (Pt2.User - Pt1.User) + (Pt2.System - Pt1.System);
  DeltaTime := St2 - St1;
  { reset values for next call in case of interval == None }
  FLastSys := St2;
  FLastProc := Pt2;
  FHasLast := True;
  { interval was too low }
  if DeltaTime = 0 then
    Exit(0);
  { This is the utilization split evenly between all CPUs. E.g. a busy loop
    process on a 2-CPU-cores system at this point is reported as 50% instead of
    100%. }
  Result := DeltaProc / DeltaTime * 100;
  { Note 1: in case of multiple threads we can get a percentage above 100%.
    Note 2: taskmgr.exe on Windows differs in that it will show 50% instead.
    Note 3: a percentage > 100 is legitimate as it can result from a process
    with multiple threads running on different CPU cores (top does the same),
    see: http://stackoverflow.com/questions/1032357
    https://github.com/giampaolo/psutil/issues/474 }
  Result := PsTypes.RoundTo(Result * Cpus, 1);
end;

procedure CheckInterval(const Interval: Double);
begin
  { DOWNPORT: raise -> error code }
  if Interval < 0 then
    raise EPyValueError.Create('interval is not positive (got ' +
      Json.PythonFloatRepr(Interval) + ')');
end;

function TPsProcess.CpuPercent(const Interval: Double): Double;
begin
  CheckInterval(Interval);
  Result := DoCpuPercent(Interval);
end;

function TPsProcess.CpuTimes: TPsProcCpuTimes;
begin
  if not (FHasTimes and (FOneshot > 0)) then
  begin
    FTimes := FPart.CpuTimes;
    FHasTimes := True;
  end;
  Result := FTimes;
end;

function TPsProcess.MemoryInfo: TPsMemory;
begin
  if not (FHasMemory and (FOneshot > 0)) then
  begin
    FMemory := FPart.MemoryInfo;
    FHasMemory := True;
  end;
  Result := FMemory;
end;

function TPsProcess.MemoryFullInfo: TPsMemory;
begin
  Result := FPart.MemoryFullInfo;
end;

{ Compare process memory to total physical system memory and calculate process
  memory utilization as a percentage. }
function TPsProcess.MemoryPercent(const MemType: string): Double;
const
  {$IFDEF WINDOWS}
  Kinds: array[0..12] of string = ('rss', 'vms', 'num_page_faults',
    'peak_wset', 'wset', 'peak_paged_pool', 'paged_pool',
    'peak_nonpaged_pool', 'nonpaged_pool', 'pagefile', 'peak_pagefile',
    'private', 'uss');
  FIRST_FULL = 12;
  {$ELSE}
  Kinds: array[0..9] of string = ('rss', 'vms', 'shared', 'text', 'lib',
    'data', 'dirty', 'uss', 'pss', 'swap');
  FIRST_FULL = 7;
  {$ENDIF}
var
  M: TPsMemory;
  I, K: Integer;
  Value, Total: Int64;
  Valid: string;
begin
  K := -1;
  Valid := '';
  for I := 0 to High(Kinds) do
  begin
    if Kinds[I] = MemType then
      K := I;
    if I > 0 then
      Valid := Valid + ', ';
    Valid := Valid + '''' + Kinds[I] + '''';
  end;
  { DOWNPORT: raise -> error code }
  if K < 0 then
    raise EPyValueError.Create('invalid memtype ' +
      StringX.PythonReprStr(MemType) + '; valid types are (' + Valid + ')');
  if K >= FIRST_FULL then
    M := MemoryFullInfo
  else
    M := MemoryInfo;
  Value := 0;
  case MemType of
    'rss': Value := M.Rss;
    'vms': Value := M.Vms;
    'shared': Value := M.Shared;
    'text': Value := M.Text;
    'lib': Value := M.Lib;
    'data': Value := M.Data;
    'dirty': Value := M.Dirty;
    'uss': Value := M.Uss;
    'pss': Value := M.Pss;
    'swap': Value := M.Swap;
    'num_page_faults': Value := M.NumPageFaults;
    'peak_wset': Value := M.PeakWset;
    'wset': Value := M.Wset;
    'peak_paged_pool': Value := M.PeakPagedPool;
    'paged_pool': Value := M.PagedPool;
    'peak_nonpaged_pool': Value := M.PeakNonpagedPool;
    'nonpaged_pool': Value := M.NonpagedPool;
    'pagefile': Value := M.PageFile;
    'peak_pagefile': Value := M.PeakPageFile;
    'private': Value := M.Private_;
  end;
  { use cached value if available }
  Total := TotalPhysical;
  if Total = 0 then
    Total := PsUtil.VirtualMemory.Total;
  if Total <= 0 then
    { we should never get here }
    raise EPyValueError.Create('can''t calculate process memory percent ' +
      'because total physical system memory is not positive (' +
      IntToStr(Total) + ')');
  Result := Value / Double(Total) * 100;
end;

function TPsProcess.MemoryMaps(Grouped: Boolean): TPsMemoryMapArray;
var
  All: TPsMemoryMapArray;
  Index: TStringList;
  I, N, At: Integer;
begin
  All := FPart.MemoryMaps;
  if not Grouped then
    Exit(All);
  Result := nil;
  SetLength(Result, Length(All));
  N := 0;
  Index := TStringList.Create;
  try
    Index.CaseSensitive := True;
    Index.UseLocale := False;
    Index.Sorted := True;
    for I := 0 to High(All) do
    begin
      if not Index.Find(All[I].Path, At) then
      begin
        Index.AddObject(All[I].Path, TObject(PtrInt(N)));
        Result[N] := All[I];
        Result[N].Addr := '';
        Result[N].Perms := '';
        Inc(N);
        Continue;
      end;
      At := PtrInt(Index.Objects[At]);
      Inc(Result[At].Rss, All[I].Rss);
      Inc(Result[At].Size, All[I].Size);
      Inc(Result[At].Pss, All[I].Pss);
      Inc(Result[At].SharedClean, All[I].SharedClean);
      Inc(Result[At].SharedDirty, All[I].SharedDirty);
      Inc(Result[At].PrivateClean, All[I].PrivateClean);
      Inc(Result[At].PrivateDirty, All[I].PrivateDirty);
      Inc(Result[At].Referenced, All[I].Referenced);
      Inc(Result[At].Anonymous, All[I].Anonymous);
      Inc(Result[At].Swap, All[I].Swap);
    end;
  finally
    Index.Free;
  end;
  SetLength(Result, N);
end;

function TPsProcess.OpenFiles: TPsOpenFileArray;
begin
  Result := FPart.OpenFiles;
end;

{ Raise error if *kind* is not valid. }
procedure CheckConnKind(const Kind: string);
var
  A, B, C, D, E: Boolean;
begin
  { DOWNPORT: raise -> error code }
  if not PsTypes.ConnKind(Kind, A, B, C, D, E) then
    raise EPyValueError.Create('invalid kind argument ' +
      StringX.PythonReprStr(Kind) + '; valid ones are: (''all'', ''tcp'', ' +
      '''tcp4'', ''udp'', ''udp4'', ''inet'', ''inet4'', ''inet6'', ' +
      '''tcp6'', ''udp6'', ''unix'')');
end;

function TPsProcess.NetConnections(const Kind: string): TPsConnectionArray;
begin
  CheckConnKind(Kind);
  Result := FPart.NetConnections(Kind);
end;

procedure TPsProcess.SendSignal(Sig: Integer);
begin
  RaiseIfPidReused;
  {$IFDEF WINDOWS}
  { DOWNPORT: raise -> error code }
  if (Sig <> 15) and not IsRunning then
    raise EPsNoSuchProcess.Create(FPid, FName, 'process no longer exists');
  {$ENDIF}
  try
    FPart.ProcPpid := FPpid;
    FPart.SendSignal(Sig);
  except
    on E: EPsNoSuchProcess do
    begin
      FGone := True;
      raise;
    end;
  end;
end;

procedure TPsProcess.Suspend;
begin
  RaiseIfPidReused;
  FPart.Suspend;
end;

procedure TPsProcess.Resume;
begin
  RaiseIfPidReused;
  FPart.Resume;
end;

procedure TPsProcess.Terminate;
begin
  RaiseIfPidReused;
  FPart.Terminate;
end;

procedure TPsProcess.Kill;
begin
  RaiseIfPidReused;
  FPart.Kill;
end;

function TPsProcess.DoWait(out ExitCode: Int64; const Timeout: Double;
  HasTimeout: Boolean): Boolean;
begin
  { DOWNPORT: raise -> error code }
  if FPid = 0 then
    raise EPyValueError.Create('can''t wait for PID 0');
  if HasTimeout and (Timeout < 0) then
    raise EPyValueError.Create('timeout must be positive or zero (got ' +
      Json.PythonFloatRepr(Timeout) + ')');
  if not FWaited then
  begin
    try
      FHasExitCode := FPart.Wait(Timeout, HasTimeout, FExitCode);
    except
      on E: EPsTimeoutExpired do
        raise EPsTimeoutExpired.Create(Timeout, FPid, FName);
    end;
    FWaited := True;
  end;
  ExitCode := FExitCode;
  Result := FHasExitCode;
end;

function TPsProcess.Wait(out ExitCode: Int64): Boolean;
begin
  Result := DoWait(ExitCode, 0, False);
end;

function TPsProcess.Wait(out ExitCode: Int64; const Timeout: Double): Boolean;
begin
  Result := DoWait(ExitCode, Timeout, True);
end;

{ ---- TPsProcessIter ---- }

constructor TPsProcessIter.Create;
begin
  inherited Create;
  FItems := TPsProcessList.Create(True);
end;

destructor TPsProcessIter.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TPsProcessIter.Refresh;
var
  All: TInt64Array;
  I, K: Integer;
  P: TPsProcess;
begin
  All := PsUtil.Pids;
  K := 0;
  for I := 0 to High(All) do
  begin
    { gone, or a PID that has another process now }
    while (K < FItems.Count) and ((FItems[K].Pid < All[I]) or
      FItems[K].FPidReused) do
      FItems.Delete(K);
    if (K = FItems.Count) or (FItems[K].Pid > All[I]) then
      { new process }
      try
        P := TPsProcess.Create(All[I]);
        FItems.Insert(K, P);
      except
        on E: EPsNoSuchProcess do
          Continue;
      end;
    Inc(K);
  end;
  while K < FItems.Count do
    FItems.Delete(K);
end;

{ ---- processes ---- }

function Pids: TInt64Array;
var
  I, K: Integer;
  V: Int64;
begin
  Result := Computer.Pids;
  for I := 1 to High(Result) do
  begin
    V := Result[I];
    K := I;
    while (K > 0) and (Result[K - 1] > V) do
    begin
      Result[K] := Result[K - 1];
      Dec(K);
    end;
    Result[K] := V;
  end;
end;

function PidExists(Pid: Int64): Boolean;
{$IFNDEF WINDOWS}
var
  P: Int64;
{$ENDIF}
begin
  if Pid < 0 then
    Exit(False);
  {$IFNDEF WINDOWS}
  { On POSIX we use os.kill() to determine PID existence. According to "man 2
    kill" PID 0 has a special meaning though: it refers to <<every process in
    the process group of the calling process>> and that is not we want to do
    here. }
  if Pid = 0 then
  begin
    Result := False;
    for P in PsUtil.Pids do
      if P = 0 then
        Result := True;
    Exit;
  end;
  if Pid > High(LongInt) then
    Exit(False);
  {$ENDIF}
  Result := Computer.PidExists(Pid);
end;

{ Convenience function which waits for a list of processes to terminate.

  Return a (gone, alive) tuple indicating which processes are gone and which
  ones are still alive.

  The gone ones will have a new *returncode* attribute indicating process exit
  status (may be None).

  *callback* is a function which gets called every time a process terminates
  (a Process instance is passed as callback argument).

  Function will return as soon as all processes terminate or when *timeout*
  occurs. Differently from Process.wait() it will not raise TimeoutExpired if
  *timeout* occurs.

  Typical use case is:
   - send SIGTERM to a list of processes
   - give them some time to terminate
   - send SIGKILL to those ones which are still alive }
procedure WaitProcs(Procs: TPsProcessList; const Timeout: Double;
  out Gone, Alive: TPsProcessList; Callback: TPsGoneProc);

  function CheckGone(P: TPsProcess; const Time: Double): Boolean;
  var
    Code: Int64;
  begin
    try
      Result := P.Wait(Code, Time) or not P.IsRunning;
    except
      on E: EPsTimeoutExpired do
        Result := False;
    end;
  end;

  procedure MoveToGone(I: Integer);
  var
    P: TPsProcess;
  begin
    P := Alive[I];
    Alive.Delete(I);
    Gone.Add(P);
    if Callback <> nil then
      Callback(P);
  end;

var
  I: Integer;
  Deadline, Left, MaxTime: Double;
  Over: Boolean;
begin
  Gone := TPsProcessList.Create(False);
  Alive := TPsProcessList.Create(False);
  for I := 0 to Procs.Count - 1 do
    if Alive.IndexOf(Procs[I]) < 0 then
      Alive.Add(Procs[I]);
  Deadline := TimeX.Monotonic + Timeout;
  Over := Timeout = 0;
  while (Alive.Count > 0) and not Over do
  begin
    { Make sure that every complete iteration (all processes) will last max 1
      sec. We do this because we don't want to wait too long on a single
      process: in case it terminates too late other processes may disappear in
      the meantime and their PID reused. }
    MaxTime := 1.0 / Alive.Count;
    I := 0;
    while I < Alive.Count do
    begin
      Left := MaxTime;
      if Timeout > 0 then
      begin
        if Deadline - TimeX.Monotonic < Left then
          Left := Deadline - TimeX.Monotonic;
        if Left <= 0 then
        begin
          Over := True;
          Break;
        end;
      end;
      if CheckGone(Alive[I], Left) then
        MoveToGone(I)
      else
        Inc(I);
    end;
  end;
  { Last attempt over processes survived so far. timeout == 0 won't make this
    function wait any further. }
  I := 0;
  while I < Alive.Count do
    if CheckGone(Alive[I], 0) then
      MoveToGone(I)
    else
      Inc(I);
end;

{ ---- processors ---- }

function CpuCount(Logical: Boolean): Integer;
begin
  if Logical then
    Result := Computer.CpuCountLogical
  else
    Result := Computer.CpuCountCores;
  if Result < 1 then
    Result := 0;
end;

function CpuTimes: TPsCpuTimes;
begin
  Result := Computer.CpuTimes;
end;

function PerCpuTimes: TPsCpuTimesArray;
begin
  Result := Computer.PerCpuTimes;
end;

{ Given a cpu_time() ntuple calculates the total CPU time (including idle
  time). }
function CpuTotTime(const T: TPsCpuTimes): Double;
begin
  Result := T.User + T.Nice + T.System + T.Idle + T.Iowait + T.Irq +
    T.Softirq + T.Steal + T.Guest + T.GuestNice;
  {$IFDEF WINDOWS}
  Result := T.User + T.System + T.Idle + T.Interrupt + T.Dpc;
  {$ENDIF}
  { On Linux guest times are already accounted in "user" or "nice" times, so we
    subtract them from total. Htop does the same. References:
    https://github.com/giampaolo/psutil/pull/940
    http://unix.stackexchange.com/questions/178045
    https://github.com/torvalds/linux/blob/
        447976ef4fd09b1be88b316d1a81553f1aa7cd07/kernel/sched/cputime.c#L158 }
  Result := Result - T.Guest;
  Result := Result - T.GuestNice;
end;

{ Given a cpu_time() ntuple calculates the busy CPU time. We do so by
  subtracting all idle CPU times. }
function CpuBusyTime(const T: TPsCpuTimes): Double;
begin
  Result := CpuTotTime(T);
  Result := Result - T.Idle;
  { Linux: "iowait" is time during which the CPU does not do anything (waits
    for IO to complete). On Linux IO wait is *not* accounted in "idle" time
    so we subtract it. Htop does the same. References:
    https://github.com/torvalds/linux/blob/
        447976ef4fd09b1be88b316d1a81553f1aa7cd07/kernel/sched/cputime.c#L244 }
  Result := Result - T.Iowait;
end;

{ CPU times are always supposed to increase over time or at least remain the
  same and that's because time cannot go backwards. Surprisingly sometimes this
  might not be the case (at least on Windows and Linux), see:
  https://github.com/giampaolo/psutil/issues/392
  https://github.com/giampaolo/psutil/issues/645
  https://github.com/giampaolo/psutil/issues/1210
  Trim negative deltas to zero to ignore decreasing fields. }
function Deltas(const T1, T2: TPsCpuTimes): TPsCpuTimes;

  function D(const A, B: Double): Double;
  begin
    Result := B - A;
    if Result < 0 then
      Result := 0;
  end;

begin
  Result.User := D(T1.User, T2.User);
  Result.System := D(T1.System, T2.System);
  Result.Idle := D(T1.Idle, T2.Idle);
  Result.Nice := D(T1.Nice, T2.Nice);
  Result.Iowait := D(T1.Iowait, T2.Iowait);
  Result.Irq := D(T1.Irq, T2.Irq);
  Result.Softirq := D(T1.Softirq, T2.Softirq);
  Result.Steal := D(T1.Steal, T2.Steal);
  Result.Guest := D(T1.Guest, T2.Guest);
  Result.GuestNice := D(T1.GuestNice, T2.GuestNice);
  Result.Interrupt := D(T1.Interrupt, T2.Interrupt);
  Result.Dpc := D(T1.Dpc, T2.Dpc);
end;

function PercentBetween(const T1, T2: TPsCpuTimes): Double;
var
  D: TPsCpuTimes;
  All: Double;
begin
  D := Deltas(T1, T2);
  All := CpuTotTime(D);
  Result := 0;
  if All <> 0 then
    Result := PsTypes.RoundTo(CpuBusyTime(D) / All * 100, 1);
end;

function TimesPercentBetween(const T1, T2: TPsCpuTimes): TPsCpuTimes;
var
  D: TPsCpuTimes;
  All, Scale: Double;

  function P(const Delta: Double): Double;
  begin
    Result := PsTypes.RoundTo(Delta * Scale, 1);
    { make sure we don't return negative values or values over 100% }
    if Result < 0 then
      Result := 0;
    if Result > 100 then
      Result := 100;
  end;

begin
  D := Deltas(T1, T2);
  All := CpuTotTime(D);
  { "scale" is the value to multiply each delta with to get percentages. We use
    "max" to avoid division by zero (if all_delta is 0, then all fields are 0
    so percentages will be 0 too. all_delta cannot be a fraction because cpu
    times are integers) }
  Scale := 100.0;
  if All > 1 then
    Scale := 100.0 / All;
  Result.User := P(D.User);
  Result.System := P(D.System);
  Result.Idle := P(D.Idle);
  Result.Nice := P(D.Nice);
  Result.Iowait := P(D.Iowait);
  Result.Irq := P(D.Irq);
  Result.Softirq := P(D.Softirq);
  Result.Steal := P(D.Steal);
  Result.Guest := P(D.Guest);
  Result.GuestNice := P(D.GuestNice);
  Result.Interrupt := P(D.Interrupt);
  Result.Dpc := P(D.Dpc);
end;

{ the place of this thread. The lock is held }
function ThreadPlace(Kind: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(LastTimes[Kind]) do
    if LastTimes[Kind][I].Thread = GetCurrentThreadId then
      Exit(I);
  Result := Length(LastTimes[Kind]);
  SetLength(LastTimes[Kind], Result + 1);
  LastTimes[Kind][Result].Thread := GetCurrentThreadId;
end;

procedure TwoTotals(Kind: Integer; const Interval: Double;
  out T1, T2: TPsCpuTimes);
var
  I: Integer;
  Has: Boolean;
begin
  CheckInterval(Interval);
  Has := False;
  if Interval > 0 then
  begin
    T1 := PsUtil.CpuTimes;
    TimeX.PySleep(Interval);
  end
  else
  begin
    Lock.Enter;
    try
      I := ThreadPlace(Kind);
      Has := LastTimes[Kind][I].HasTotal;
      T1 := LastTimes[Kind][I].Total;
    finally
      Lock.Leave;
    end;
    if not Has then
      T1 := PsUtil.CpuTimes;
  end;
  T2 := PsUtil.CpuTimes;
  Lock.Enter;
  try
    I := ThreadPlace(Kind);
    LastTimes[Kind][I].Total := T2;
    LastTimes[Kind][I].HasTotal := True;
  finally
    Lock.Leave;
  end;
end;

procedure TwoPerCpu(Kind: Integer; const Interval: Double;
  out T1, T2: TPsCpuTimesArray);
var
  I: Integer;
begin
  CheckInterval(Interval);
  T1 := nil;
  if Interval > 0 then
  begin
    T1 := PsUtil.PerCpuTimes;
    TimeX.PySleep(Interval);
  end
  else
  begin
    Lock.Enter;
    try
      T1 := Copy(LastTimes[Kind][ThreadPlace(Kind)].PerCpu);
    finally
      Lock.Leave;
    end;
    if T1 = nil then
      T1 := PsUtil.PerCpuTimes;
  end;
  T2 := PsUtil.PerCpuTimes;
  Lock.Enter;
  try
    I := ThreadPlace(Kind);
    LastTimes[Kind][I].PerCpu := Copy(T2);
  finally
    Lock.Leave;
  end;
  { zip() }
  if Length(T1) > Length(T2) then
    SetLength(T1, Length(T2))
  else if Length(T2) > Length(T1) then
    SetLength(T2, Length(T1));
end;

function CpuPercent(const Interval: Double): Double;
var
  T1, T2: TPsCpuTimes;
begin
  TwoTotals(0, Interval, T1, T2);
  Result := PercentBetween(T1, T2);
end;

function PerCpuPercent(const Interval: Double): TDoubleArray;
var
  T1, T2: TPsCpuTimesArray;
  I: Integer;
begin
  TwoPerCpu(0, Interval, T1, T2);
  Result := nil;
  SetLength(Result, Length(T1));
  for I := 0 to High(T1) do
    Result[I] := PercentBetween(T1[I], T2[I]);
end;

function CpuTimesPercent(const Interval: Double): TPsCpuTimes;
var
  T1, T2: TPsCpuTimes;
begin
  TwoTotals(1, Interval, T1, T2);
  Result := TimesPercentBetween(T1, T2);
end;

function PerCpuTimesPercent(const Interval: Double): TPsCpuTimesArray;
var
  T1, T2: TPsCpuTimesArray;
  I: Integer;
begin
  TwoPerCpu(1, Interval, T1, T2);
  Result := nil;
  SetLength(Result, Length(T1));
  for I := 0 to High(T1) do
    Result[I] := TimesPercentBetween(T1[I], T2[I]);
end;

function CpuStats: TPsCpuStats;
begin
  Result := Computer.CpuStats;
end;

function PerCpuFreq: TPsCpuFreqArray;
begin
  Result := Computer.CpuFreq;
end;

function CpuFreq(out Freq: TPsCpuFreq): Boolean;
var
  All: TPsCpuFreqArray;
  I: Integer;
begin
  Freq := Default(TPsCpuFreq);
  All := Computer.CpuFreq;
  Result := All <> nil;
  if not Result then
    Exit;
  if Length(All) = 1 then
  begin
    Freq := All[0];
    Exit;
  end;
  for I := 0 to High(All) do
  begin
    Freq.Current := Freq.Current + All[I].Current;
    Freq.Min := Freq.Min + All[I].Min;
    Freq.Max := Freq.Max + All[I].Max;
  end;
  Freq.Current := Freq.Current / Length(All);
  Freq.Min := Freq.Min / Length(All);
  Freq.Max := Freq.Max / Length(All);
end;

procedure GetLoadAvg(out Load1, Load5, Load15: Double);
begin
  Computer.GetLoadAvg(Load1, Load5, Load15);
end;

{ ---- memory and disks ---- }

function VirtualMemory: TPsVirtualMemory;
begin
  Result := Computer.VirtualMemory;
  { cached for later use in Process.memory_percent() }
  TotalPhysical := Result.Total;
end;

function SwapMemory: TPsSwapMemory;
begin
  Result := Computer.SwapMemory;
end;

function DiskUsage(const Path: string): TPsDiskUsage;
begin
  Result := Computer.DiskUsage(Path);
end;

function DiskPartitions(All: Boolean): TPsDiskPartArray;
begin
  Result := Computer.DiskPartitions(All);
end;

{ the counters, which go on rising with NoWrap }
function Wrapped(const Raw: TPsCountersArray; Wrap: TPsWrapNumbers;
  NoWrap: Boolean): TPsCountersArray;
begin
  if not NoWrap or (Raw = nil) then
    Exit(Raw);
  Lock.Enter;
  try
    Result := Wrap.Run(Raw);
  finally
    Lock.Leave;
  end;
end;

{ the sum of all in one item }
function Summed(const All: TPsCountersArray): TPsCounters;
var
  I, K: Integer;
begin
  Result.Name := '';
  Result.Values := nil;
  SetLength(Result.Values, Length(All[0].Values));
  for I := 0 to High(All) do
    for K := 0 to High(Result.Values) do
      Inc(Result.Values[K], All[I].Values[K]);
end;

function ToDiskIo(const C: TPsCounters): TPsDiskIo;
begin
  Result := Default(TPsDiskIo);
  Result.Name := C.Name;
  Result.ReadCount := C.Values[0];
  Result.WriteCount := C.Values[1];
  Result.ReadBytes := C.Values[2];
  Result.WriteBytes := C.Values[3];
  Result.ReadTime := C.Values[4];
  Result.WriteTime := C.Values[5];
  if Length(C.Values) > 8 then
  begin
    Result.ReadMergedCount := C.Values[6];
    Result.WriteMergedCount := C.Values[7];
    Result.BusyTime := C.Values[8];
  end;
end;

function DiskIoTotal(out Io: TPsDiskIo; NoWrap: Boolean): Boolean;
var
  Raw: TPsCountersArray;
begin
  Io := Default(TPsDiskIo);
  Raw := Wrapped(Computer.DiskIoCounters(False), DiskWrap, NoWrap);
  Result := Raw <> nil;
  if Result then
    Io := ToDiskIo(Summed(Raw));
end;

function DiskIoCounters(NoWrap: Boolean): TPsDiskIoArray;
var
  Raw: TPsCountersArray;
  I: Integer;
begin
  Raw := Wrapped(Computer.DiskIoCounters(True), DiskWrap, NoWrap);
  Result := nil;
  SetLength(Result, Length(Raw));
  for I := 0 to High(Raw) do
    Result[I] := ToDiskIo(Raw[I]);
end;

procedure DiskIoCacheClear;
begin
  Lock.Enter;
  DiskWrap.CacheClear;
  Lock.Leave;
end;

{ ---- the network ---- }

function ToNetIo(const C: TPsCounters): TPsNetIo;
begin
  Result.Name := C.Name;
  Result.BytesSent := C.Values[0];
  Result.BytesRecv := C.Values[1];
  Result.PacketsSent := C.Values[2];
  Result.PacketsRecv := C.Values[3];
  Result.ErrIn := C.Values[4];
  Result.ErrOut := C.Values[5];
  Result.DropIn := C.Values[6];
  Result.DropOut := C.Values[7];
end;

function NetIoTotal(out Io: TPsNetIo; NoWrap: Boolean): Boolean;
var
  Raw: TPsCountersArray;
begin
  Io := Default(TPsNetIo);
  Raw := Wrapped(Computer.NetIoCounters, NetWrap, NoWrap);
  Result := Raw <> nil;
  if Result then
    Io := ToNetIo(Summed(Raw));
end;

function NetIoCounters(NoWrap: Boolean): TPsNetIoArray;
var
  Raw: TPsCountersArray;
  I: Integer;
begin
  Raw := Wrapped(Computer.NetIoCounters, NetWrap, NoWrap);
  Result := nil;
  SetLength(Result, Length(Raw));
  for I := 0 to High(Raw) do
    Result[I] := ToNetIo(Raw[I]);
end;

procedure NetIoCacheClear;
begin
  Lock.Enter;
  NetWrap.CacheClear;
  Lock.Leave;
end;

function NetConnections(const Kind: string): TPsConnectionArray;
begin
  CheckConnKind(Kind);
  Result := Computer.NetConnections(Kind);
end;

function NetIfAddrs: TPsNicAddrArray;
const
  Separator = {$IFDEF WINDOWS}'-'{$ELSE}':'{$ENDIF};
var
  Raw: TPsNicAddrArray;
  Used: array of Boolean;
  A: TPsNicAddr;
  I, K, N, P, Count: Integer;
begin
  Raw := Computer.NetIfAddrs;
  { sorted by the family }
  for I := 1 to High(Raw) do
  begin
    A := Raw[I];
    K := I;
    while (K > 0) and (Raw[K - 1].Family > A.Family) do
    begin
      Raw[K] := Raw[K - 1];
      Dec(K);
    end;
    Raw[K] := A;
  end;
  { all of one card together, in the order in which the cards appear }
  Result := nil;
  SetLength(Result, Length(Raw));
  Used := nil;
  SetLength(Used, Length(Raw));
  N := 0;
  for I := 0 to High(Raw) do
    if not Used[I] then
      for K := I to High(Raw) do
        if not Used[K] and (Raw[K].Name = Raw[I].Name) then
        begin
          Used[K] := True;
          A := Raw[K];
          if A.Family = AF_LINK then
          begin
            { The linux kernel may return an incomplete MAC address in which
              case we fill the missing parts with zeros }
            Count := 0;
            for P := 1 to Length(A.Address) do
              if A.Address[P] = Separator then
                Inc(Count);
            for P := Count to 4 do
              A.Address := A.Address + Separator + '00';
          end;
          Result[N] := A;
          Inc(N);
        end;
end;

function NetIfStats: TPsNicStatsArray;
begin
  Result := Computer.NetIfStats;
end;

{ ---- sensors, and the rest ---- }

function SensorsTemperatures(Fahrenheit: Boolean): TPsTemperatureArray;
var
  I: Integer;

  function Convert(const N: Double): Double;
  begin
    Result := N;
    if Fahrenheit then
      Result := N * 9 / 5 + 32;
  end;

begin
  Result := Computer.SensorsTemperatures;
  for I := 0 to High(Result) do
    with Result[I] do
    begin
      Current := Convert(Current);
      if HasHigh then
        High := Convert(High);
      if HasCritical then
        Critical := Convert(Critical);
      if HasHigh and (High <> 0) and
        (not HasCritical or (Critical = 0)) then
      begin
        Critical := High;
        HasCritical := True;
      end
      else if HasCritical and (Critical <> 0) and
        (not HasHigh or (High = 0)) then
      begin
        High := Critical;
        HasHigh := True;
      end;
    end;
end;

function SensorsFans: TPsFanArray;
begin
  Result := Computer.SensorsFans;
end;

function SensorsBattery(out Battery: TPsBattery): Boolean;
begin
  Result := Computer.SensorsBattery(Battery);
end;

function BootTime: Double;
begin
  Result := Computer.BootTime;
end;

function Users: TPsUserArray;
begin
  Result := Computer.Users;
end;

{ the state at the start of the program, for the first CpuPercent }
procedure RememberStart;
var
  Kind, I: Integer;
begin
  for Kind := 0 to 1 do
  begin
    I := ThreadPlace(Kind);
    try
      LastTimes[Kind][I].Total := Computer.CpuTimes;
      LastTimes[Kind][I].HasTotal := True;
      LastTimes[Kind][I].PerCpu := Computer.PerCpuTimes;
    except
      { Don't want to crash at import time. }
      on E: Exception do ;
    end;
  end;
end;

initialization
  Lock := TCriticalSection.Create;
  DiskWrap := TPsWrapNumbers.Create;
  NetWrap := TPsWrapNumbers.Create;
  {$IF defined(LINUX)}
  Computer := TLinuxPlatform.Create;
  {$ELSEIF defined(WINDOWS)}
  Computer := TWindowsPlatform.Create;
  {$ELSE}
  Computer := TPsPlatform.Create;
  {$ENDIF}
  RememberStart;

finalization
  Computer.Free;
  DiskWrap.Free;
  NetWrap.Free;
  Lock.Free;

end.
