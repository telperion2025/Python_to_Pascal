unit PsWindows;

{ PsWindows - the part of PsUtil for Windows, from the Windows API. It also
  has the services: WinServiceIter and WinServiceGet. A program uses PsUtil
  for all the rest.

  Translated from psutil 7.2.2: _pswindows.py and arch/windows/*.c and *.h
  (BSD-3-Clause; see NOTICE.md and LICENSE-psutil.txt).

  Adaptations:
    - ReadTime and WriteTime of a disk are milliseconds, as the
      documentation of psutil says. psutil 7.2.2 gives seconds there.
    - An IPv6 address has no Netmask. psutil 7.2.2 shows the mask of an IPv4
      address of the same card when that one comes first.
    - A battery whose time is not known gives POWER_TIME_UNKNOWN. psutil
      7.2.2 gives 4294967295.
    - A process without a command line has an empty one. CommandLineToArgvW
      answers with the program that asks.
    - The names of open files are asked for in a thread, which is stopped
      after 0.1 seconds, as in psutil: the question for the name of a pipe
      may never be answered.
    - A 32-bit program cannot read the folder and the environment of a
      64-bit process: EPsAccessDenied. psutil reads them with functions of
      Windows for this.
    - Under Wine 9, which cannot answer the question for the path of a
      program that psutil asks, Exe takes QueryFullProcessImageName.
    - The services are records with functions. Pid is -1 for None.
    - On other systems the unit is empty. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

{$IFDEF WINDOWS}

uses
  Windows, SysUtils, PyTypes, PyErrors, PsTypes;

type
  TWindowsProcess = class(TPsProcessPart)
  private
    FOneshot, FHasInfo, FHasExe: Boolean;
    FExe: string;
    { proc_info() }
    FInfo: record
      Handles, CtxSwitches, NumThreads: Integer;
      User, Kernel, Created: Double;
      Io: TPsIo;
      Memory: TPsMemory;
    end;
    procedure Gone;
    procedure Denied(const Text: string = '');
    procedure Failed(Code: DWORD);
    procedure FailedNt(Code: LongInt);
    procedure MustRun;
    function Open(Access: DWORD): THandle;
    function ProcInfo(out AllSuspended: Boolean): Boolean;
    procedure NeedInfo;
    function ReadParams(Kind: Integer): UnicodeString;
    function QueryCmdLine: UnicodeString;
    function RetryPartial(Kind: Integer): UnicodeString;
    procedure Times(out User, Kernel, Created: Double);
    procedure SetSuspended(Value: Boolean);
  public
    procedure OneshotEnter; override;
    procedure OneshotExit; override;
    function Identity: Double; override;
    function Name: string; override;
    function Exe: string; override;
    function CmdLine: TStringArray; override;
    function Environ: TPsEnviron; override;
    function Username: string; override;
    function IoCounters: TPsIo; override;
    function CpuTimes: TPsProcCpuTimes; override;
    function Wait(const Timeout: Double; HasTimeout: Boolean;
      out ExitCode: Int64): Boolean; override;
    function CreateTime: Double; override;
    function MemoryInfo: TPsMemory; override;
    function MemoryFullInfo: TPsMemory; override;
    function MemoryMaps: TPsMemoryMapArray; override;
    function Cwd: string; override;
    function NumCtxSwitches: TPsCtxSwitches; override;
    function NumThreads: Integer; override;
    function Threads: TPsThreadArray; override;
    function NiceGet: Integer; override;
    procedure NiceSet(Value: Integer); override;
    function IoNiceGet: TPsIoNice; override;
    procedure IoNiceSet(IoClass, Value: Integer); override;
    function CpuAffinityGet: TIntArray; override;
    procedure CpuAffinitySet(const Cpus: TIntArray); override;
    function EligibleCpus: TIntArray; override;
    function Status: string; override;
    function OpenFiles: TPsOpenFileArray; override;
    function NetConnections(const Kind: string): TPsConnectionArray;
      override;
    function NumHandles: Integer; override;
    function Ppid: Int64; override;
    procedure SendSignal(Sig: Integer); override;
    procedure Suspend; override;
    procedure Resume; override;
    procedure Terminate; override;
    procedure Kill; override;
  end;

  TWindowsPlatform = class(TPsPlatform)
  private
    FLastBootTime: Double;
    FLoadStarted: Boolean;
  public
    function NewProcess(APid: Int64): TPsProcessPart; override;
    function Pids: TInt64Array; override;
    function PidExists(APid: Int64): Boolean; override;
    function PpidMap: TPsPidPairArray; override;
    function VirtualMemory: TPsVirtualMemory; override;
    function SwapMemory: TPsSwapMemory; override;
    function CpuTimes: TPsCpuTimes; override;
    function PerCpuTimes: TPsCpuTimesArray; override;
    function CpuCountLogical: Integer; override;
    function CpuCountCores: Integer; override;
    function CpuStats: TPsCpuStats; override;
    function CpuFreq: TPsCpuFreqArray; override;
    procedure GetLoadAvg(out Load1, Load5, Load15: Double); override;
    function DiskUsage(const Path: string): TPsDiskUsage; override;
    function DiskPartitions(All: Boolean): TPsDiskPartArray; override;
    function DiskIoCounters(PerDisk: Boolean): TPsCountersArray; override;
    function NetIoCounters: TPsCountersArray; override;
    function NetConnections(const Kind: string): TPsConnectionArray;
      override;
    function NetIfAddrs: TPsNicAddrArray; override;
    function NetIfStats: TPsNicStatsArray; override;
    function SensorsBattery(out Battery: TPsBattery): Boolean; override;
    function BootTime: Double; override;
    function Users: TPsUserArray; override;
  end;

  { WindowsService. The functions other than Name and DisplayName ask
    Windows each time. They raise EPsNoSuchProcess when the service does not
    exist any more, and EPsAccessDenied }
  TWinService = record
  private
    FName, FDisplayName: string;
    procedure Failed(Code: DWORD);
    function Open(Access: DWORD): THandle;
    procedure QueryConfig(out ADisplayName, ABinPath, AUsername,
      AStartType: string);
    procedure QueryStatus(out AStatus: string; out APid: Int64);
  public
    function Name: string;
    function DisplayName: string;
    function BinPath: string;
    function Username: string;
    { 'automatic', 'manual' or 'disabled' }
    function StartType: string;
    { -1 when it does not run }
    function Pid: Int64;
    { 'running', 'paused', 'start_pending', 'pause_pending',
      'continue_pending', 'stop_pending' or 'stopped' }
    function Status: string;
    function Description: string;
    function ToString: string;
  end;
  TWinServiceArray = array of TWinService;

{ All services }
function WinServiceIter: TWinServiceArray;
{ The service with the name AName, 'alg' for example }
function WinServiceGet(const AName: string): TWinService;

{$ENDIF}

implementation

{$IFDEF WINDOWS}

uses
  Math, StringX, SocketX, PyStr, TimeX, OsPath;

const
  STATUS_INVALID_INFO_CLASS = LongInt($C0000003);
  STATUS_INFO_LENGTH_MISMATCH = LongInt($C0000004);
  STATUS_BUFFER_TOO_SMALL = LongInt($C0000023);
  STATUS_ACCESS_DENIED = LongInt($C0000022);
  STATUS_NOT_FOUND = LongInt($C0000225);
  STATUS_BUFFER_OVERFLOW = LongInt($80000005);

  PROCESS_QUERY_LIMITED_INFORMATION = $1000;
  PROCESS_SUSPEND_RESUME = $0800;

  KIND_CMDLINE = 0;
  KIND_CWD = 1;
  KIND_ENVIRON = 2;

  LOADAVG_FACTOR_1F = 0.9200444146293232478931553241;
  LOADAVG_FACTOR_5F = 0.9834714538216174894737477501;
  LOADAVG_FACTOR_15F = 0.9944598480048967508795473394;
  SAMPLING_INTERVAL = 5;

{$PUSH}
{$PACKRECORDS C}
type
  TNtString = record
    Length, MaximumLength: Word;
    Buffer: PWideChar;
  end;
  PNtString = ^TNtString;

  TProcessorTimes = record
    IdleTime, KernelTime, UserTime, DpcTime, InterruptTime: Int64;
    InterruptCount: ULONG;
  end;
  TInterruptInfo = record
    ContextSwitches, DpcCount, DpcRate, TimeIncrement: ULONG;
    DpcBypassCount, ApcBypassCount: ULONG;
  end;
  TPowerInfo = record
    Number, MaxMhz, CurrentMhz, MhzLimit: ULONG;
    MaxIdleState, CurrentIdleState: ULONG;
  end;

  TThreadInfo = record
    KernelTime, UserTime, CreateTime: Int64;
    WaitTime: ULONG;
    StartAddress: Pointer;
    UniqueProcess, UniqueThread: THandle;
    Priority, BasePriority: LONG;
    ContextSwitches, ThreadState, WaitReason: ULONG;
  end;
  TProcessInfo = record
    NextEntryOffset, NumberOfThreads: ULONG;
    Spare: array[0..2] of Int64;
    CreateTime, UserTime, KernelTime: Int64;
    ImageName: TNtString;
    BasePriority: LONG;
    UniqueProcessId, InheritedFromUniqueProcessId: PtrUInt;
    HandleCount, SessionId: ULONG;
    PageDirectoryBase, PeakVirtualSize, VirtualSize: PtrUInt;
    PageFaultCount: DWORD;
    PeakWorkingSetSize, WorkingSetSize: PtrUInt;
    QuotaPeakPagedPoolUsage, QuotaPagedPoolUsage: PtrUInt;
    QuotaPeakNonPagedPoolUsage, QuotaNonPagedPoolUsage: PtrUInt;
    PagefileUsage, PeakPagefileUsage, PrivatePageCount: PtrUInt;
    ReadOperationCount, WriteOperationCount, OtherOperationCount: Int64;
    ReadTransferCount, WriteTransferCount, OtherTransferCount: Int64;
    Threads: array[0..0] of TThreadInfo;
  end;
  PProcessInfo = ^TProcessInfo;
  PThreadInfo = ^TThreadInfo;

  THandleEntry = record
    Obj: Pointer;
    UniqueProcessId: PtrUInt;
    HandleValue: THandle;
    GrantedAccess: ULONG;
    CreatorBackTraceIndex, ObjectTypeIndex: Word;
    HandleAttributes, Reserved: ULONG;
  end;
  PHandleEntry = ^THandleEntry;
  THandleTable = record
    NumberOfHandles, Reserved: PtrUInt;
    Handles: array[0..0] of THandleEntry;
  end;
  PHandleTable = ^THandleTable;

  TProcessIdInfo = record
    ProcessId: PtrUInt;
    ImageName: TNtString;
  end;

  TPerformanceInfo = record
    cb: DWORD;
    CommitTotal, CommitLimit, CommitPeak: SIZE_T;
    PhysicalTotal, PhysicalAvailable, SystemCache: SIZE_T;
    KernelTotal, KernelPaged, KernelNonpaged, PageSize: SIZE_T;
    HandleCount, ProcessCount, ThreadCount: DWORD;
  end;
  TMemoryCounters = record
    cb, PageFaultCount: DWORD;
    PeakWorkingSetSize, WorkingSetSize: SIZE_T;
    QuotaPeakPagedPoolUsage, QuotaPagedPoolUsage: SIZE_T;
    QuotaPeakNonPagedPoolUsage, QuotaNonPagedPoolUsage: SIZE_T;
    PagefileUsage, PeakPagefileUsage, PrivateUsage: SIZE_T;
  end;
  TIoCounts = record
    ReadOperationCount, WriteOperationCount, OtherOperationCount: QWord;
    ReadTransferCount, WriteTransferCount, OtherTransferCount: QWord;
  end;
  TDiskPerformance = record
    BytesRead, BytesWritten, ReadTime, WriteTime, IdleTime: Int64;
    ReadCount, WriteCount, QueueDepth, SplitCount: DWORD;
    QueryTime: Int64;
    StorageDeviceNumber: DWORD;
    StorageManagerName: array[0..7] of WideChar;
  end;
  TPdhValue = record
    CStatus: DWORD;
    DoubleValue: Double;
  end;

  { SOCKET_ADDRESS: there are 4 bytes after it in a 64-bit program }
  TSocketAddress = record
    Sockaddr: PByte;
    SockaddrLength: LongInt;
  end;
  PUnicastAddress = ^TUnicastAddress;
  TUnicastAddress = record
    Length, Flags: ULONG;
    Next: PUnicastAddress;
    Address: TSocketAddress;
    PrefixOrigin, SuffixOrigin, DadState: LongInt;
    ValidLifetime, PreferredLifetime, LeaseLifetime: ULONG;
    OnLinkPrefixLength: Byte;
  end;
  PAdapter = ^TAdapter;
  TAdapter = record
    Length, IfIndex: ULONG;
    Next: PAdapter;
    AdapterName: PChar;
    FirstUnicastAddress: PUnicastAddress;
    FirstAnycastAddress, FirstMulticastAddress, FirstDnsServer: Pointer;
    DnsSuffix, Description, FriendlyName: PWideChar;
    PhysicalAddress: array[0..7] of Byte;
    PhysicalAddressLength: DWORD;
  end;
  { MIB_IF_ROW2 }
  TIfRow2 = record
    InterfaceLuid: QWord;
    InterfaceIndex: ULONG;
    InterfaceGuid: TGUID;
    Alias, Description: array[0..256] of WideChar;
    PhysicalAddressLength: ULONG;
    PhysicalAddress, PermanentPhysicalAddress: array[0..31] of Byte;
    Mtu, IfType: ULONG;
    TunnelType, MediaType, PhysicalMediumType: LongInt;
    AccessType, DirectionType: LongInt;
    Flags: Byte;
    OperStatus, AdminStatus, MediaConnectState: LongInt;
    NetworkGuid: TGUID;
    ConnectionType: LongInt;
    TransmitLinkSpeed, ReceiveLinkSpeed: QWord;
    InOctets, InUcastPkts, InNUcastPkts, InDiscards, InErrors: QWord;
    InUnknownProtos, InUcastOctets, InMulticastOctets: QWord;
    InBroadcastOctets, OutOctets, OutUcastPkts, OutNUcastPkts: QWord;
    OutDiscards, OutErrors, OutUcastOctets, OutMulticastOctets: QWord;
    OutBroadcastOctets, OutQLen: QWord;
  end;
  { MIB_IFROW }
  TIfRow = record
    wszName: array[0..255] of WideChar;
    dwIndex, dwType, dwMtu, dwSpeed, dwPhysAddrLen: DWORD;
    bPhysAddr: array[0..7] of Byte;
    dwAdminStatus, dwOperStatus, dwLastChange, dwInOctets: DWORD;
    dwInUcastPkts, dwInNUcastPkts, dwInDiscards, dwInErrors: DWORD;
    dwInUnknownProtos, dwOutOctets, dwOutUcastPkts: DWORD;
    dwOutNUcastPkts, dwOutDiscards, dwOutErrors, dwOutQLen: DWORD;
    dwDescrLen: DWORD;
    bDescr: array[0..255] of Char;
  end;
  PIfRow = ^TIfRow;

  TIp6 = array[0..15] of Byte;
  TTcpRow = record
    State, LocalAddr, LocalPort, RemoteAddr, RemotePort: DWORD;
    OwningPid: DWORD;
  end;
  PTcpRow = ^TTcpRow;
  TTcp6Row = record
    LocalAddr: TIp6;
    LocalScopeId, LocalPort: DWORD;
    RemoteAddr: TIp6;
    RemoteScopeId, RemotePort, State, OwningPid: DWORD;
  end;
  PTcp6Row = ^TTcp6Row;
  TUdpRow = record
    LocalAddr, LocalPort, OwningPid: DWORD;
  end;
  PUdpRow = ^TUdpRow;
  TUdp6Row = record
    LocalAddr: TIp6;
    LocalScopeId, LocalPort, OwningPid: DWORD;
  end;
  PUdp6Row = ^TUdp6Row;

  TSessionInfo = record
    SessionId: DWORD;
    WinStationName: PWideChar;
    State: LongInt;
  end;
  PSessionInfo = ^TSessionInfo;
  { WTSINFOW }
  TWtsInfo = record
    State: LongInt;
    SessionId, IncomingBytes, OutgoingBytes, IncomingFrames: DWORD;
    OutgoingFrames, IncomingCompressedBytes: DWORD;
    OutgoingCompressedBytes: DWORD;
    WinStationName: array[0..31] of WideChar;
    Domain: array[0..16] of WideChar;
    UserName: array[0..20] of WideChar;
    ConnectTime, DisconnectTime, LastInputTime, LogonTime: Int64;
    CurrentTime: Int64;
  end;
  PWtsInfo = ^TWtsInfo;

  TProcessEntry = record
    dwSize, cntUsage, ProcessID: DWORD;
    DefaultHeapID: ULONG_PTR;
    ModuleID, cntThreads, ParentProcessID: DWORD;
    pcPriClassBase: LONG;
    dwFlags: DWORD;
    szExeFile: array[0..259] of WideChar;
  end;
  TThreadEntry = record
    dwSize, cntUsage, ThreadID, OwnerProcessID: DWORD;
    tpBasePri, tpDeltaPri: LONG;
    dwFlags: DWORD;
  end;

  TServiceStatus = record
    dwServiceType, dwCurrentState, dwControlsAccepted: DWORD;
    dwWin32ExitCode, dwServiceSpecificExitCode, dwCheckPoint: DWORD;
    dwWaitHint, dwProcessId, dwServiceFlags: DWORD;
  end;
  PServiceStatus = ^TServiceStatus;
  TServiceEntry = record
    lpServiceName, lpDisplayName: PWideChar;
    Status: TServiceStatus;
  end;
  PServiceEntry = ^TServiceEntry;
  TServiceConfig = record
    dwServiceType, dwStartType, dwErrorControl: DWORD;
    lpBinaryPathName, lpLoadOrderGroup: PWideChar;
    dwTagId: DWORD;
    lpDependencies, lpServiceStartName, lpDisplayName: PWideChar;
  end;
  PServiceConfig = ^TServiceConfig;
{$POP}

  { what the thread that asks for the name of a file works on }
  TNameTask = record
    Handle: THandle;
    Buffer: PNtString;
    Size: ULONG;
    Status: LongInt;
  end;
  PNameTask = ^TNameTask;

  TTcpTableFunc = function(Table: Pointer; var Size: DWORD; Order: BOOL;
    Family: ULONG; Kind: LongInt; Reserved: ULONG): DWORD; stdcall;

const
  NAME_BUFFER = 65536 + 64;
  FILE_VOLUME_IS_COMPRESSED = $8000;
  FILE_SUPPORTS_REPARSE_POINTS = $80;
  FILE_READ_ONLY_VOLUME = $80000;
  ERROR_NOT_FOUND = 1168;

function NtQuerySystemInformation(InfoClass: ULONG; Info: Pointer;
  Size: ULONG; Needed: PULONG): LongInt; stdcall; external 'ntdll.dll';
function NtQueryInformationProcess(Process: THandle; InfoClass: ULONG;
  Info: Pointer; Size: ULONG; Needed: PULONG): LongInt; stdcall;
  external 'ntdll.dll';
function NtSetInformationProcess(Process: THandle; InfoClass: ULONG;
  Info: Pointer; Size: ULONG): LongInt; stdcall; external 'ntdll.dll';
function NtQueryVirtualMemory(Process: THandle; Address: Pointer;
  InfoClass: ULONG; Info: Pointer; Size: SIZE_T; Needed: Pointer): LongInt;
  stdcall; external 'ntdll.dll';
function NtQueryObject(Handle: THandle; InfoClass: ULONG; Info: Pointer;
  Size: ULONG; Needed: PULONG): LongInt; stdcall; external 'ntdll.dll';
function NtSuspendProcess(Process: THandle): LongInt; stdcall;
  external 'ntdll.dll';
function NtResumeProcess(Process: THandle): LongInt; stdcall;
  external 'ntdll.dll';
function RtlNtStatusToDosErrorNoTeb(Status: LongInt): ULONG; stdcall;
  external 'ntdll.dll';

function GetSystemTimes(out Idle, Kernel, User: TFileTime): BOOL; stdcall;
  external 'kernel32.dll';
function GetActiveProcessorCount(Group: Word): DWORD; stdcall;
  external 'kernel32.dll';
function GetLogicalProcessorInformationEx(Relation: LongInt;
  Buffer: Pointer; var Size: DWORD): BOOL; stdcall;
  external 'kernel32.dll';
function GetTickCount64: QWord; stdcall; external 'kernel32.dll';
function GetProcessIoCounters(Process: THandle; out Counters: TIoCounts):
  BOOL; stdcall; external 'kernel32.dll';
function GetProcessHandleCount(Process: THandle; out Count: DWORD): BOOL;
  stdcall; external 'kernel32.dll';
function AskAffinity(Process: THandle; out Mask, SystemMask: PtrUInt): BOOL;
  stdcall; external 'kernel32.dll' name 'GetProcessAffinityMask';
function SetAffinity(Process: THandle; Mask: PtrUInt): BOOL;
  stdcall; external 'kernel32.dll' name 'SetProcessAffinityMask';
function QueryFullProcessImageNameW(Process: THandle; Flags: DWORD;
  Name: PWideChar; var Size: DWORD): BOOL; stdcall;
  external 'kernel32.dll';
function OpenThread(Access: DWORD; Inherit: BOOL; Id: DWORD): THandle;
  stdcall; external 'kernel32.dll';
function CreateToolhelp32Snapshot(Flags, Pid: DWORD): THandle; stdcall;
  external 'kernel32.dll';
function Process32FirstW(Snap: THandle; var Entry: TProcessEntry): BOOL;
  stdcall; external 'kernel32.dll';
function Process32NextW(Snap: THandle; var Entry: TProcessEntry): BOOL;
  stdcall; external 'kernel32.dll';
function Thread32First(Snap: THandle; var Entry: TThreadEntry): BOOL;
  stdcall; external 'kernel32.dll';
function Thread32Next(Snap: THandle; var Entry: TThreadEntry): BOOL;
  stdcall; external 'kernel32.dll';
function DiskFreeSpace(Path: PWideChar; out Avail, Total, Free: QWord):
  BOOL; stdcall; external 'kernel32.dll' name 'GetDiskFreeSpaceExW';
function FindFirstVolumeMountPointW(Root, Name: PWideChar; Size: DWORD):
  THandle; stdcall; external 'kernel32.dll';
function FindNextVolumeMountPointW(Find: THandle; Name: PWideChar;
  Size: DWORD): BOOL; stdcall; external 'kernel32.dll';
function FindVolumeMountPointClose(Find: THandle): BOOL; stdcall;
  external 'kernel32.dll';
function RegisterWaitForSingleObject(out Wait: THandle; Obj: THandle;
  Callback, Context: Pointer; Milliseconds, Flags: DWORD): BOOL; stdcall;
  external 'kernel32.dll';

function EnumProcesses(Ids: PDWORD; Size: DWORD; out Needed: DWORD): BOOL;
  stdcall; external 'psapi.dll';
function GetPerformanceInfo(out Info: TPerformanceInfo; Size: DWORD): BOOL;
  stdcall; external 'psapi.dll';
function GetProcessMemoryInfo(Process: THandle; out Info: TMemoryCounters;
  Size: DWORD): BOOL; stdcall; external 'psapi.dll';
function GetMappedFileNameW(Process: THandle; Address: Pointer;
  Name: PWideChar; Size: DWORD): DWORD; stdcall; external 'psapi.dll';

function CallNtPowerInformation(Level: LongInt; InBuffer: Pointer;
  InSize: ULONG; OutBuffer: Pointer; OutSize: ULONG): LongInt; stdcall;
  external 'powrprof.dll';

function PdhOpenQueryW(Source: PWideChar; Data: DWORD_PTR;
  out Query: THandle): LongInt; stdcall; external 'pdh.dll';
function PdhAddEnglishCounterW(Query: THandle; Path: PWideChar;
  Data: DWORD_PTR; out Counter: THandle): LongInt; stdcall;
  external 'pdh.dll';
function PdhCollectQueryData(Query: THandle): LongInt; stdcall;
  external 'pdh.dll';
function PdhCollectQueryDataEx(Query: THandle; Seconds: DWORD;
  Event: THandle): LongInt; stdcall; external 'pdh.dll';
function PdhGetFormattedCounterValue(Counter: THandle; Format: DWORD;
  Kind: PDWORD; out Value: TPdhValue): LongInt; stdcall;
  external 'pdh.dll';
function PdhRemoveCounter(Counter: THandle): LongInt; stdcall;
  external 'pdh.dll';
function PdhCloseQuery(Query: THandle): LongInt; stdcall;
  external 'pdh.dll';

function GetAdaptersAddresses(Family, Flags: ULONG; Reserved: Pointer;
  Addresses: PAdapter; var Size: ULONG): ULONG; stdcall;
  external 'iphlpapi.dll';
function GetIfEntry2(var Row: TIfRow2): ULONG; stdcall;
  external 'iphlpapi.dll';
function GetIfTable(Table: Pointer; var Size: ULONG; Order: BOOL): DWORD;
  stdcall; external 'iphlpapi.dll';
function GetExtendedTcpTable(Table: Pointer; var Size: DWORD; Order: BOOL;
  Family: ULONG; Kind: LongInt; Reserved: ULONG): DWORD; stdcall;
  external 'iphlpapi.dll';
function GetExtendedUdpTable(Table: Pointer; var Size: DWORD; Order: BOOL;
  Family: ULONG; Kind: LongInt; Reserved: ULONG): DWORD; stdcall;
  external 'iphlpapi.dll';

function WTSEnumerateSessionsW(Server: THandle; Reserved, Version: DWORD;
  out Sessions: PSessionInfo; out Count: DWORD): BOOL; stdcall;
  external 'wtsapi32.dll';
function WTSQuerySessionInformationW(Server: THandle; Session: DWORD;
  InfoClass: LongInt; out Buffer: Pointer; out Bytes: DWORD): BOOL; stdcall;
  external 'wtsapi32.dll';
procedure WTSFreeMemory(Memory: Pointer); stdcall; external 'wtsapi32.dll';

function CommandLineToArgvW(Line: PWideChar; out Count: LongInt):
  PPWideChar; stdcall; external 'shell32.dll';

function OpenSCManagerW(Machine, Database: PWideChar; Access: DWORD):
  THandle; stdcall; external 'advapi32.dll';
function OpenServiceW(Manager: THandle; Name: PWideChar; Access: DWORD):
  THandle; stdcall; external 'advapi32.dll';
function CloseServiceHandle(Handle: THandle): BOOL; stdcall;
  external 'advapi32.dll';
function EnumServicesStatusExW(Manager: THandle; Level: LongInt;
  Kind, State: DWORD; Services: Pointer; Size: DWORD;
  out Needed, Count: DWORD; var Resume: DWORD; Group: PWideChar): BOOL;
  stdcall; external 'advapi32.dll';
function QueryServiceConfigW(Service: THandle; Config: Pointer;
  Size: DWORD; out Needed: DWORD): BOOL; stdcall; external 'advapi32.dll';
function QueryServiceConfig2W(Service: THandle; Level: DWORD;
  Buffer: Pointer; Size: DWORD; out Needed: DWORD): BOOL; stdcall;
  external 'advapi32.dll';
function QueryServiceStatusEx(Service: THandle; Level: LongInt;
  Buffer: Pointer; Size: DWORD; out Needed: DWORD): BOOL; stdcall;
  external 'advapi32.dll';

{ ---- helpers ---- }

function ToWide(const S: string): UnicodeString;
begin
  Result := UTF8Decode(S);
end;

function ToText(const S: UnicodeString): string;
begin
  Result := UTF8Encode(S);
end;

function PtrText(P: PWideChar): string;
begin
  Result := '';
  if P <> nil then
    Result := ToText(UnicodeString(P));
end;

function IsPermission(Code: DWORD): Boolean;
begin
  Result := (Code = ERROR_ACCESS_DENIED) or (Code = 1314);
end;

{ the error of Windows for a status, as psutil_SetFromNTStatusErr }
function NtToWin(Status: LongInt): DWORD;
begin
  { FACILITY_NTWIN32 }
  if (DWORD(Status) shr 16) and $1FFF = 7 then
    Result := DWORD(Status) and $FFFF
  else
    Result := RtlNtStatusToDosErrorNoTeb(Status);
end;

{ psutil_oserror() where no process is concerned }
procedure OsFailed(Code: DWORD);
begin
  { DOWNPORT: raise -> error code }
  if IsPermission(Code) then
    raise EPsAccessDenied.Create(-1);
  raise PyErrors.PyWindowsError(LongInt(Code));
end;

procedure NtFailed(Status: LongInt);
begin
  OsFailed(NtToWin(Status));
end;

procedure RunFailed(const Text: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyRuntimeError.Create(Text);
end;

{ 100 ns to seconds }
function Seconds(const T: TFileTime): Double;
begin
  Result := T.dwHighDateTime * 429.4967296 + T.dwLowDateTime * 1e-7;
end;

function Seconds(T: Int64): Double;
begin
  Result := Int64(T shr 32) * 429.4967296 + (T and $FFFFFFFF) * 1e-7;
end;

{ _to_unix_time }
function UnixTime(T: Int64): Double;
begin
  { 100-nanosecond intervals between 1601 and 1970 }
  Result := (T - 116444736000000000) / 10000000;
end;

function FileTimeValue(const T: TFileTime): Int64;
begin
  Result := (Int64(T.dwHighDateTime) shl 32) or T.dwLowDateTime;
end;

{ QueryDosDevice of psutil: the letter of a device }
function DriveOfDevice(const Device: string): string;
var
  Letter: WideChar;
  Name: UnicodeString;
  Target: array[0..511] of WideChar;
begin
  for Letter := 'A' to 'Z' do
  begin
    Name := UnicodeString(Letter) + ':';
    Target[0] := #0;
    if (QueryDosDeviceW(PWideChar(Name), @Target[0], 511) <> 0) and
      (PtrText(@Target[0]) = Device) then
      Exit(ToText(Name));
  end;
  Result := '';
end;

function DosPath(const S: string): string;
begin
  Result := PsTypes.ConvertDosPath(S, @DriveOfDevice);
end;

{ ---- one process ---- }

{ NoSuchProcess }
procedure TWindowsProcess.Gone;
begin
  { DOWNPORT: raise -> error code }
  raise EPsNoSuchProcess.Create(FPid, ProcName);
end;

procedure TWindowsProcess.Denied(const Text: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPsAccessDenied.Create(FPid, ProcName, Text);
end;

{ convert_oserror }
procedure TWindowsProcess.Failed(Code: DWORD);
begin
  if IsPermission(Code) then
    Denied;
  { DOWNPORT: raise -> error code }
  raise PyErrors.PyWindowsError(LongInt(Code));
end;

procedure TWindowsProcess.FailedNt(Code: LongInt);
begin
  Failed(NtToWin(Code));
end;

function AllPids: TInt64Array;
var
  Ids: array of DWORD;
  Needed: DWORD;
  I: Integer;
begin
  Ids := nil;
  repeat
    SetLength(Ids, Length(Ids) + 1024);
    if not EnumProcesses(@Ids[0], Length(Ids) * SizeOf(DWORD), Needed) then
      OsFailed(GetLastError);
  until Needed < DWORD(Length(Ids)) * SizeOf(DWORD);
  Result := nil;
  SetLength(Result, Needed div SizeOf(DWORD));
  for I := 0 to High(Result) do
    Result[I] := Ids[I];
end;

function PidInPids(APid: Int64): Boolean;
var
  P: Int64;
begin
  for P in AllPids do
    if P = APid then
      Exit(True);
  Result := False;
end;

type
  TOpenResult = (orOpen, orGone, orDenied, orFailed);

{ psutil_check_phandle(OpenProcess(...)). With orOpen the caller closes the
  handle, with orFailed Code is the error }
function OpenPid(APid: Int64; Access: DWORD; out Handle: THandle;
  out Code: DWORD): TOpenResult;
var
  ExitCode: DWORD;
begin
  Handle := OpenProcess(Access, False, DWORD(APid));
  Code := GetLastError;
  if Handle = 0 then
  begin
    if Code = ERROR_INVALID_PARAMETER then
      Exit(orGone);
    if Code = ERROR_SUCCESS then
    begin
      { Yeah, it's this bad. https://github.com/giampaolo/psutil/issues/1877 }
      if PidInPids(APid) then
        Exit(orDenied);
      Exit(orGone);
    end;
    Exit(orFailed);
  end;
  if GetExitCodeProcess(Handle, ExitCode) then
  begin
    { XXX - maybe STILL_ACTIVE is not fully reliable as per:
      http://stackoverflow.com/questions/1591342/#comment47830782_1591379 }
    if (ExitCode = STILL_ACTIVE) or PidInPids(APid) then
      Exit(orOpen);
    CloseHandle(Handle);
    Handle := 0;
    Exit(orGone);
  end;
  Code := GetLastError;
  if Code = ERROR_ACCESS_DENIED then
    Exit(orOpen);
  CloseHandle(Handle);
  Handle := 0;
  Result := orFailed;
end;

{ psutil_pid_is_running }
function PidIsRunning(APid: Int64): Boolean;
var
  Handle: THandle;
  Code: DWORD;
begin
  { Special case for PID 0 System Idle Process }
  if APid = 0 then
    Exit(True);
  if (APid < 0) or (APid > High(DWORD)) then
    Exit(False);
  if OpenPid(APid, PROCESS_QUERY_LIMITED_INFORMATION, Handle, Code) =
    orOpen then
  begin
    CloseHandle(Handle);
    Exit(True);
  end;
  Result := PidInPids(APid);
end;

procedure TWindowsProcess.MustRun;
begin
  if not PidIsRunning(FPid) then
    Gone;
end;

{ psutil_handle_from_pid }
function TWindowsProcess.Open(Access: DWORD): THandle;
var
  Code: DWORD;
begin
  if FPid = 0 then
    Denied;
  case OpenPid(FPid, Access, Result, Code) of
    orGone: Gone;
    orDenied: Denied;
    orFailed: Failed(Code);
  end;
end;

procedure TWindowsProcess.OneshotEnter;
begin
  FOneshot := True;
  FHasInfo := False;
  FHasExe := False;
end;

procedure TWindowsProcess.OneshotExit;
begin
  FOneshot := False;
end;

{ psutil_get_proc_info: Windows' own list of the processes. It works for all
  of them, but it takes longer }
function TWindowsProcess.ProcInfo(out AllSuspended: Boolean): Boolean;
var
  Buffer: TByteArray;
  Size: ULONG;
  Answer: LongInt;
  P: PProcessInfo;
  T: PThreadInfo;
  I: Integer;
  Switches: DWORD;
begin
  Buffer := nil;
  Size := $4000;
  repeat
    SetLength(Buffer, Size);
    { SystemProcessInformation }
    Answer := NtQuerySystemInformation(5, @Buffer[0], Size, @Size);
    if Size < ULONG(Length(Buffer)) then
      Size := Length(Buffer);
    Inc(Size, 4096);
  until (Answer <> STATUS_BUFFER_TOO_SMALL) and
    (Answer <> STATUS_INFO_LENGTH_MISMATCH);
  if Answer < 0 then
    FailedNt(Answer);
  P := PProcessInfo(@Buffer[0]);
  while Int64(P^.UniqueProcessId) <> FPid do
  begin
    if P^.NextEntryOffset = 0 then
      Gone;
    P := PProcessInfo(PByte(P) + P^.NextEntryOffset);
  end;

  AllSuspended := True;
  Switches := 0;
  T := @P^.Threads[0];
  for I := 1 to P^.NumberOfThreads do
  begin
    Switches := DWORD((Int64(Switches) + T^.ContextSwitches) and $FFFFFFFF);
    { Waiting, Suspended }
    if (T^.ThreadState <> 5) or (T^.WaitReason <> 5) then
      AllSuspended := False;
    Inc(T);
  end;
  FInfo.Handles := P^.HandleCount;
  FInfo.CtxSwitches := Integer(Switches and $7FFFFFFF);
  FInfo.NumThreads := P^.NumberOfThreads;
  FInfo.User := Seconds(P^.UserTime);
  FInfo.Kernel := Seconds(P^.KernelTime);
  FInfo.Created := 0;
  if (FPid <> 0) and (FPid <> 4) then
    FInfo.Created := UnixTime(P^.CreateTime);
  FInfo.Io := Default(TPsIo);
  FInfo.Io.ReadCount := P^.ReadOperationCount;
  FInfo.Io.WriteCount := P^.WriteOperationCount;
  FInfo.Io.ReadBytes := P^.ReadTransferCount;
  FInfo.Io.WriteBytes := P^.WriteTransferCount;
  FInfo.Io.OtherCount := P^.OtherOperationCount;
  FInfo.Io.OtherBytes := P^.OtherTransferCount;
  FInfo.Memory := Default(TPsMemory);
  FInfo.Memory.NumPageFaults := P^.PageFaultCount;
  FInfo.Memory.PeakWset := P^.PeakWorkingSetSize;
  FInfo.Memory.Wset := P^.WorkingSetSize;
  FInfo.Memory.PeakPagedPool := P^.QuotaPeakPagedPoolUsage;
  FInfo.Memory.PagedPool := P^.QuotaPagedPoolUsage;
  FInfo.Memory.PeakNonpagedPool := P^.QuotaPeakNonPagedPoolUsage;
  FInfo.Memory.NonpagedPool := P^.QuotaNonPagedPoolUsage;
  FInfo.Memory.PageFile := P^.PagefileUsage;
  FInfo.Memory.PeakPageFile := P^.PeakPagefileUsage;
  FInfo.Memory.Private_ := P^.PrivatePageCount;
  Result := True;
end;

{ Process._proc_info }
procedure TWindowsProcess.NeedInfo;
var
  Dummy: Boolean;
begin
  if not (FOneshot and FHasInfo) then
    FHasInfo := ProcInfo(Dummy);
end;

{ Return process name, which on Windows is always the final part of the
  executable. }
function TWindowsProcess.Name: string;
var
  P: Integer;
begin
  { This is how PIDs 0 and 4 are always represented in taskmgr and
    process-hacker. }
  if FPid = 0 then
    Exit('System Idle Process');
  if FPid = 4 then
    Exit('System');
  Result := Exe;
  P := Length(Result);
  while (P > 0) and not (Result[P] in ['\', '/', ':']) do
    Dec(P);
  Delete(Result, 1, P);
end;

{ psutil_proc_exe. NtQuerySystemInformation works for processes of other
  users too, which QueryFullProcessImageName does not }
function TWindowsProcess.Exe: string;
var
  Info: TProcessIdInfo;
  Buffer: UnicodeString;
  Answer: LongInt;
  Handle: THandle;
  Size, Code: DWORD;
begin
  if FOneshot and FHasExe then
    Exit(FExe);
  if FPid = 0 then
    Denied;
  MustRun;
  Buffer := '';
  SetLength(Buffer, $7FFF);
  Info := Default(TProcessIdInfo);
  Info.ProcessId := PtrUInt(FPid);
  Info.ImageName.MaximumLength := $7FFE * 2;
  Info.ImageName.Buffer := PWideChar(Buffer);
  { SystemProcessIdInformation }
  Answer := NtQuerySystemInformation(88, @Info, SizeOf(Info), nil);
  if Answer = STATUS_INVALID_INFO_CLASS then
  begin
    { not in psutil: Wine does not know the question }
    Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
    Size := Length(Buffer);
    Code := 0;
    if not QueryFullProcessImageNameW(Handle, 0, PWideChar(Buffer), Size)
      then
      Code := GetLastError;
    CloseHandle(Handle);
    if Code <> 0 then
      Failed(Code);
    Info.ImageName.Length := Size * 2;
  end
  else if Answer < 0 then
  begin
    MustRun;
    FailedNt(Answer);
  end;
  SetLength(Buffer, Info.ImageName.Length div 2);
  Result := ToText(Buffer);
  { May be "Registry", "MemCompression", ... }
  if (Result <> '') and (Result[1] = '\') then
    Result := DosPath(Result);
  FExe := Result;
  FHasExe := True;
end;

{ Reads the command line, the folder or the environment in the memory of the
  process: psutil_get_process_data }
function TWindowsProcess.ReadParams(Kind: Integer): UnicodeString;
var
  Handle: THandle;
  { the addresses in there have 4 or 8 bytes }
  Wide: Boolean;

  procedure Fail(Code: DWORD);
  begin
    { ERROR_NOACCESS: this occurs with Skype }
    if Code = 998 then
      Denied;
    Failed(Code);
  end;

  procedure Read(Address: PtrUInt; Data: Pointer; Size: SIZE_T);
  var
    Done: SIZE_T;
  begin
    Done := 0;
    if not ReadProcessMemory(Handle, Pointer(Address), Data, Size, Done) then
      Fail(GetLastError);
  end;

  function ReadAddress(Address: PtrUInt): PtrUInt;
  var
    Short: DWORD;
  begin
    if Wide then
      Read(Address, @Result, SizeOf(Result))
    else
    begin
      Read(Address, @Short, SizeOf(Short));
      Result := Short;
    end;
  end;

var
  Answer: LongInt;
  Peb, Params, Source: PtrUInt;
  Basic: array[0..5] of PtrUInt;
  Size: SIZE_T;
  Short: Word;
  Region: TMemoryBasicInformation;
  {$IFNDEF WIN64}
  Mine, Theirs: BOOL;
  {$ENDIF}
begin
  Result := '';
  Handle := Open(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ);
  try
    Peb := 0;
    {$IFDEF WIN64}
    { a 32-bit process has a PEB of its own; ProcessWow64Information }
    Answer := NtQueryInformationProcess(Handle, 26, @Peb, SizeOf(Peb), nil);
    if Answer < 0 then
      FailedNt(Answer);
    Wide := Peb = 0;
    {$ELSE}
    Wide := False;
    if not IsWow64Process(GetCurrentProcess, @Mine) or
      not IsWow64Process(Handle, @Theirs) then
      Failed(GetLastError);
    if Mine and not Theirs then
      Denied('can''t query 64-bit process in 32-bit-WoW mode');
    {$ENDIF}
    if Peb = 0 then
    begin
      FillChar(Basic, SizeOf(Basic), 0);
      { ProcessBasicInformation }
      Answer := NtQueryInformationProcess(Handle, 0, @Basic, SizeOf(Basic),
        nil);
      if Answer < 0 then
        FailedNt(Answer);
      Peb := Basic[1];
    end;
    { PEB.ProcessParameters, and there the places of CommandLine,
      CurrentDirectory and Environment }
    if Wide then
    begin
      Params := ReadAddress(Peb + $20);
      Source := Params + $70;
      if Kind = KIND_CWD then
        Source := Params + $38;
      if Kind = KIND_ENVIRON then
        Source := Params + $80;
    end
    else
    begin
      Params := ReadAddress(Peb + $10);
      Source := Params + $40;
      if Kind = KIND_CWD then
        Source := Params + $24;
      if Kind = KIND_ENVIRON then
        Source := Params + $48;
    end;
    if Kind = KIND_ENVIRON then
    begin
      Source := ReadAddress(Source);
      { the rest of the memory region: psutil_get_process_region_size }
      Region := Default(TMemoryBasicInformation);
      if VirtualQueryEx(Handle, Pointer(Source), Region, SizeOf(Region)) =
        0 then
        Failed(GetLastError);
      Size := Region.RegionSize - (Source - PtrUInt(Region.BaseAddress));
    end
    else
    begin
      Read(Source, @Short, SizeOf(Short));
      Size := Short;
      if Wide then
        Source := ReadAddress(Source + 8)
      else
        Source := ReadAddress(Source + 4);
    end;
    if Size = 0 then
      Exit;
    SetLength(Result, Size div 2);
    if Size > 1 then
      Read(Source, @Result[1], Size div 2 * 2);
  finally
    CloseHandle(Handle);
  end;
end;

{ psutil_cmdline_query_proc: Get process cmdline by using
  NtQueryInformationProcess. This is a method alternative to PEB which is less
  likely to result in AccessDenied. Requires Windows 8.1+. }
function TWindowsProcess.QueryCmdLine: UnicodeString;
var
  Handle: THandle;
  Answer: LongInt;
  Size: ULONG;
  Buffer: TByteArray;
  Text: PNtString;
begin
  Result := '';
  Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
  try
    Size := 0;
    { ProcessCommandLineInformation }
    Answer := NtQueryInformationProcess(Handle, 60, nil, 0, @Size);
    { https://github.com/giampaolo/psutil/issues/1501 }
    if Answer = STATUS_NOT_FOUND then
      Denied;
    if (Answer <> STATUS_BUFFER_OVERFLOW) and
      (Answer <> STATUS_BUFFER_TOO_SMALL) and
      (Answer <> STATUS_INFO_LENGTH_MISMATCH) then
      FailedNt(Answer);
    Buffer := nil;
    SetLength(Buffer, Size + 16);
    Answer := NtQueryInformationProcess(Handle, 60, @Buffer[0], Size, @Size);
    if Answer < 0 then
      FailedNt(Answer);
    Text := PNtString(@Buffer[0]);
    SetString(Result, Text^.Buffer, Text^.Length div 2);
  finally
    CloseHandle(Handle);
  end;
end;

{ retry_error_partial_copy: Workaround for
  https://github.com/giampaolo/psutil/issues/875.
  See: https://stackoverflow.com/questions/4457745#4457745 }
function TWindowsProcess.RetryPartial(Kind: Integer): UnicodeString;
const
  Tries = 33;
var
  Delay: Double;
  I: Integer;
  Text: string;
begin
  Delay := 0.0001;
  Text := '';
  for I := 1 to Tries do
  begin
    try
      Exit(ReadParams(Kind));
    except
      on E: EPsAccessDenied do
      begin
        if Kind <> KIND_CMDLINE then
          raise;
        { PEB method detects cmdline changes but requires more privileges:
          https://github.com/giampaolo/psutil/pull/1398 }
        Exit(QueryCmdLine);
      end;
      on E: EPyOSError do
      begin
        { ERROR_PARTIAL_COPY }
        if E.WinError <> 299 then
          raise;
        Text := E.Message;
      end;
    end;
    TimeX.PySleep(Delay);
    Delay := Min(Delay * 2, 0.04);
  end;
  Result := '';
  Denied('retried ' + IntToStr(Tries) + ' times, converted to AccessDenied ' +
    'as it''s still returning ' + Text);
end;

function TWindowsProcess.CmdLine: TStringArray;
var
  Line: UnicodeString;
  Args, P: PPWideChar;
  Count, I: LongInt;
begin
  Result := nil;
  if (FPid = 0) or (FPid = 4) then
    Exit;
  MustRun;
  Line := RetryPartial(KIND_CMDLINE);
  if Line = '' then
    Exit;
  Args := CommandLineToArgvW(PWideChar(Line), Count);
  if Args = nil then
    Failed(GetLastError);
  SetLength(Result, Count);
  P := Args;
  for I := 0 to Count - 1 do
  begin
    Result[I] := PtrText(P^);
    Inc(P);
  end;
  LocalFree(HLOCAL(Args));
end;

function TWindowsProcess.Environ: TPsEnviron;
begin
  Result := nil;
  if (FPid = 0) or (FPid = 4) then
    Exit;
  MustRun;
  Result := PsTypes.ParseEnvironBlock(ToText(RetryPartial(KIND_ENVIRON)),
    True);
end;

function TWindowsProcess.Cwd: string;
var
  P: Integer;
  S: UnicodeString;
begin
  if (FPid = 0) or (FPid = 4) then
    Denied;
  MustRun;
  { return a normalized pathname since the native C function appends "\\" at
    the and of the path }
  S := RetryPartial(KIND_CWD);
  P := Pos(WideChar(#0), S);
  if P > 0 then
    SetLength(S, P - 1);
  Result := OsPath.NtPathLib.NormPath(ToText(S));
end;

function TWindowsProcess.Ppid: Int64;
var
  Pair: TPsPidPair;
  Map: TWindowsPlatform;
begin
  Map := TWindowsPlatform.Create;
  try
    for Pair in Map.PpidMap do
      if Pair.Pid = FPid then
        Exit(Pair.Ppid);
  finally
    Map.Free;
  end;
  Result := 0;
  Gone;
end;

function TWindowsProcess.MemoryInfo: TPsMemory;
var
  Handle: THandle;
  C: TMemoryCounters;
  Ok: Boolean;
  Code: DWORD;
begin
  try
    Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
    Ok := GetProcessMemoryInfo(Handle, C, SizeOf(C));
    Code := GetLastError;
    CloseHandle(Handle);
    if not Ok then
      Failed(Code);
    Result := Default(TPsMemory);
    Result.NumPageFaults := C.PageFaultCount;
    Result.PeakWset := C.PeakWorkingSetSize;
    Result.Wset := C.WorkingSetSize;
    Result.PeakPagedPool := C.QuotaPeakPagedPoolUsage;
    Result.PagedPool := C.QuotaPagedPoolUsage;
    Result.PeakNonpagedPool := C.QuotaPeakNonPagedPoolUsage;
    Result.NonpagedPool := C.QuotaNonPagedPoolUsage;
    Result.PageFile := C.PagefileUsage;
    Result.PeakPageFile := C.PeakPagefileUsage;
    Result.Private_ := C.PrivateUsage;
  except
    { TODO: the C ext can probably be refactored in order to get this from
      cext.proc_info() }
    on E: EPsAccessDenied do
    begin
      NeedInfo;
      Result := FInfo.Memory;
    end;
  end;
  { on Windows RSS == WorkingSetSize and VSM == PagefileUsage.
    Underlying C function returns fields of PROCESS_MEMORY_COUNTERS struct. }
  Result.Rss := Result.Wset;
  Result.Vms := Result.PageFile;
end;

{ psutil_proc_memory_uss: returns the USS of the process. Reference:
  https://dxr.mozilla.org/mozilla-central/source/xpcom/base/
      nsMemoryReporterManager.cpp }
function TWindowsProcess.MemoryFullInfo: TPsMemory;
var
  Handle: THandle;
  Buffer: array of PtrUInt;
  Answer: LongInt;
  I, Count: PtrUInt;
  Info: TSystemInfo;
begin
  Result := MemoryInfo;
  Handle := Open(PROCESS_QUERY_INFORMATION);
  try
    Buffer := nil;
    SetLength(Buffer, $8000 div SizeOf(PtrUInt));
    repeat
      { MemoryWorkingSetInformation }
      Answer := NtQueryVirtualMemory(Handle, nil, 1, @Buffer[0],
        Length(Buffer) * SizeOf(PtrUInt), nil);
      if Answer <> STATUS_INFO_LENGTH_MISMATCH then
        Break;
      { Fail if we're resizing the buffer to something very large. }
      if Length(Buffer) * SizeOf(PtrUInt) > 128 * 1024 * 1024 then
        RunFailed('NtQueryVirtualMemory bufsize is too large');
      SetLength(Buffer, Length(Buffer) * 2);
    until False;
    if Answer < 0 then
    begin
      if Answer = STATUS_ACCESS_DENIED then
        Denied;
      MustRun;
      FailedNt(Answer);
    end;
  finally
    CloseHandle(Handle);
  end;
  Count := 0;
  { This is what we count as shared pages: Shared is bit 8, ShareCount the
    bits 5 to 7 }
  I := 1;
  while I <= Buffer[0] do
  begin
    if (Buffer[I] and $100 = 0) or ((Buffer[I] shr 5) and 7 <= 1) then
      Inc(Count);
    Inc(I);
  end;
  GetSystemInfo(Info);
  Result.Uss := Int64(Count) * Info.dwPageSize;
end;

{ get_region_protection_string }
function ProtectionText(Protection: ULONG): string;
begin
  case Protection and $FF of
    PAGE_NOACCESS: Result := '';
    PAGE_READONLY: Result := 'r';
    PAGE_READWRITE: Result := 'rw';
    PAGE_WRITECOPY: Result := 'wc';
    PAGE_EXECUTE: Result := 'x';
    PAGE_EXECUTE_READ: Result := 'xr';
    PAGE_EXECUTE_READWRITE: Result := 'xrw';
    PAGE_EXECUTE_WRITECOPY: Result := 'xwc';
  else
    Result := '?';
  end;
end;

{ Return a list of process's memory mappings. }
function TWindowsProcess.MemoryMaps: TPsMemoryMapArray;
var
  Handle: THandle;
  Address, Last: PtrUInt;
  Info: TMemoryBasicInformation;
  Sys: TSystemInfo;
  FileName: array[0..32767] of WideChar;
  N: Integer;
begin
  Result := nil;
  Handle := Open(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ);
  try
    GetSystemInfo(Sys);
    Last := PtrUInt(Sys.lpMaximumApplicationAddress);
    Address := 0;
    N := 0;
    Info := Default(TMemoryBasicInformation);
    while VirtualQueryEx(Handle, Pointer(Address), Info, SizeOf(Info)) <> 0
      do
    begin
      if Address > Last then
        Break;
      FileName[0] := #0;
      if GetMappedFileNameW(Handle, Pointer(Address), @FileName[0],
        Length(FileName)) <> 0 then
      begin
        if N = Length(Result) then
          SetLength(Result, N * 2 + 16);
        Result[N].Addr := '0x' + LowerCase(HexStr(Pointer(Address)));
        while (Length(Result[N].Addr) > 3) and (Result[N].Addr[3] = '0') do
          Delete(Result[N].Addr, 3, 1);
        Result[N].Perms := ProtectionText(Info.Protect);
        Result[N].Path := DosPath(PtrText(@FileName[0]));
        Result[N].Rss := Info.RegionSize;
        Inc(N);
      end;
      if Info.RegionSize > High(PtrUInt) - Address then
        Break;
      Inc(Address, Info.RegionSize);
    end;
    SetLength(Result, N);
  finally
    CloseHandle(Handle);
  end;
end;

procedure TWindowsProcess.Kill;
var
  Handle: THandle;
  Code: DWORD;
begin
  if FPid = 0 then
    Denied;
  Handle := Open(PROCESS_TERMINATE or PROCESS_QUERY_LIMITED_INFORMATION);
  Code := 0;
  { SIGTERM is the exit code }
  if not TerminateProcess(Handle, 15) then
    Code := GetLastError;
  CloseHandle(Handle);
  { ERROR_ACCESS_DENIED may happen if the process already died. See:
    https://github.com/giampaolo/psutil/issues/1099
    http://bugs.python.org/issue14252 }
  if (Code <> 0) and (Code <> ERROR_ACCESS_DENIED) then
    Failed(Code);
end;

procedure TWindowsProcess.Terminate;
begin
  Kill;
end;

procedure TWindowsProcess.SendSignal(Sig: Integer);
begin
  case Sig of
    15: Kill;
    { CTRL_C_EVENT and CTRL_BREAK_EVENT }
    0, 1:
      if not GenerateConsoleCtrlEvent(Sig, DWORD(FPid)) then
        Failed(GetLastError);
  else
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('only SIGTERM, CTRL_C_EVENT and ' +
      'CTRL_BREAK_EVENT signals are supported on Windows');
  end;
end;

function TWindowsProcess.Wait(const Timeout: Double; HasTimeout: Boolean;
  out ExitCode: Int64): Boolean;
var
  Handle: THandle;
  Milliseconds, Answer, Code, Err: DWORD;
  StopAt, Delay: Double;
begin
  Milliseconds := INFINITE;
  StopAt := 0;
  if HasTimeout then
  begin
    { WaitForSingleObject() expects time in milliseconds. }
    Milliseconds := DWORD(Trunc(Min(Timeout * 1000, 2147483647)));
    StopAt := TimeX.Monotonic + Timeout;
  end;
  ExitCode := 0;
  Result := False;
  if FPid = 0 then
    Denied;
  Handle := OpenProcess(SYNCHRONIZE or PROCESS_QUERY_INFORMATION, False,
    DWORD(FPid));
  if Handle = 0 then
  begin
    { no such process; we do not want to raise NSP but return None instead. }
    Err := GetLastError;
    if Err <> ERROR_INVALID_PARAMETER then
      Failed(Err);
  end
  else
  begin
    Answer := WaitForSingleObject(Handle, Milliseconds);
    Err := GetLastError;
    Code := 0;
    if (Answer <> WAIT_FAILED) and (Answer <> WAIT_TIMEOUT) and
      (Answer <> WAIT_ABANDONED) and not GetExitCodeProcess(Handle, Code)
      then
    begin
      Answer := WAIT_FAILED;
      Err := GetLastError;
    end;
    CloseHandle(Handle);
    { DOWNPORT: raise -> error code }
    if Answer = WAIT_TIMEOUT then
      raise EPsTimeoutExpired.Create(Timeout, FPid, ProcName);
    if Answer = WAIT_FAILED then
      Failed(Err);
    { WaitForSingleObject() returned WAIT_ABANDONED, according to MSDN
      something about a mutex: there is no exit code }
    if Answer <> WAIT_ABANDONED then
    begin
      ExitCode := LongInt(Code);
      Result := True;
    end;
  end;

  { At this point WaitForSingleObject() returned WAIT_OBJECT_0, meaning the
    process is gone. Stupidly there are cases where its PID may still stick
    around so we do a further internal polling. }
  Delay := 0.0001;
  while PidIsRunning(FPid) do
  begin
    { DOWNPORT: raise -> error code }
    if HasTimeout and (TimeX.Monotonic >= StopAt) then
      raise EPsTimeoutExpired.Create(Timeout, FPid, ProcName);
    TimeX.PySleep(Delay);
    { incremental delay }
    Delay := Min(Delay * 2, 0.04);
  end;
end;

function TWindowsProcess.Username: string;
var
  Process, Token: THandle;
  Buffer: TByteArray;
  Size, NameSize, DomainSize, Code: DWORD;
  Account, Domain: UnicodeString;
  Use: SID_NAME_USE;
begin
  if (FPid = 0) or (FPid = 4) then
    Exit('NT AUTHORITY\SYSTEM');
  { _psutil_user_token_from_pid }
  Process := Open(PROCESS_QUERY_LIMITED_INFORMATION);
  Token := 0;
  if not OpenProcessToken(Process, TOKEN_QUERY, @Token) then
  begin
    Code := GetLastError;
    CloseHandle(Process);
    Failed(Code);
  end;
  CloseHandle(Process);
  Buffer := nil;
  try
    Size := $100;
    repeat
      SetLength(Buffer, Size);
      if GetTokenInformation(Token, Windows.TokenUser, @Buffer[0], Size,
        Size) then
        Break;
      Code := GetLastError;
      if Code <> ERROR_INSUFFICIENT_BUFFER then
        Failed(Code);
    until False;
  finally
    CloseHandle(Token);
  end;
  NameSize := $100;
  DomainSize := $100;
  Account := '';
  Domain := '';
  repeat
    SetLength(Account, NameSize);
    SetLength(Domain, DomainSize);
    { a TOKEN_USER begins with the address of the SID }
    if LookupAccountSidW(nil, PPointer(@Buffer[0])^, PWideChar(Account),
      NameSize, PWideChar(Domain), DomainSize, Use) then
      Break;
    Code := GetLastError;
    { From MS doc: ERROR_NONE_MAPPED if a network time-out prevents the
      function from finding the name }
    if Code = 1332 then
      Denied;
    if Code <> ERROR_INSUFFICIENT_BUFFER then
      Failed(Code);
  until False;
  Result := PtrText(PWideChar(Domain)) + '\' + PtrText(PWideChar(Account));
end;

{ psutil_proc_times }
procedure TWindowsProcess.Times(out User, Kernel, Created: Double);
var
  Handle: THandle;
  TCreate, TExit, TKernel, TUser: TFileTime;
  Ok: Boolean;
  Code: DWORD;
begin
  Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
  Ok := GetProcessTimes(Handle, TCreate, TExit, TKernel, TUser);
  Code := GetLastError;
  CloseHandle(Handle);
  if not Ok then
  begin
    { usually means the process has died so we throw a NoSuchProcess here }
    if Code = ERROR_ACCESS_DENIED then
      Gone;
    Failed(Code);
  end;
  User := Seconds(TUser);
  Kernel := Seconds(TKernel);
  Created := UnixTime(FileTimeValue(TCreate));
end;

{ create_time(fast_only=True) }
function TWindowsProcess.Identity: Double;
var
  User, Kernel: Double;
begin
  Times(User, Kernel, Result);
end;

{ Note: proc_times() not put under oneshot() 'cause create_time() is already
  cached by the main Process class. }
function TWindowsProcess.CreateTime: Double;
begin
  try
    Result := Identity;
  except
    on E: EPsAccessDenied do
    begin
      NeedInfo;
      Result := FInfo.Created;
    end;
  end;
end;

function TWindowsProcess.CpuTimes: TPsProcCpuTimes;
var
  Created: Double;
begin
  Result := Default(TPsProcCpuTimes);
  { Children user/system times are not retrievable (set to 0). }
  try
    Times(Result.User, Result.System, Created);
  except
    on E: EPsAccessDenied do
    begin
      NeedInfo;
      Result.User := FInfo.User;
      Result.System := FInfo.Kernel;
    end;
  end;
end;

function TWindowsProcess.NumThreads: Integer;
begin
  NeedInfo;
  Result := FInfo.NumThreads;
end;

function TWindowsProcess.NumCtxSwitches: TPsCtxSwitches;
begin
  { only voluntary ctx switches are supported }
  NeedInfo;
  Result.Voluntary := FInfo.CtxSwitches;
  Result.Involuntary := 0;
end;

function TWindowsProcess.Threads: TPsThreadArray;
var
  Snap, Thread: THandle;
  Entry: TThreadEntry;
  TCreate, TExit, TKernel, TUser: TFileTime;
  N: Integer;
  Ok: Boolean;
  Code: DWORD;
begin
  Result := nil;
  { raise AD instead of returning 0 as procexp is able to retrieve useful
    information somehow }
  if FPid = 0 then
    Denied;
  MustRun;
  { TH32CS_SNAPTHREAD }
  Snap := CreateToolhelp32Snapshot(4, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Failed(GetLastError);
  try
    { Fill in the size of the structure before using it }
    Entry := Default(TThreadEntry);
    Entry.dwSize := SizeOf(Entry);
    if not Thread32First(Snap, Entry) then
      Failed(GetLastError);
    N := 0;
    { Walk the thread snapshot to find all threads of the process. If the
      thread belongs to the process, increase the counter. }
    repeat
      if Int64(Entry.OwnerProcessID) <> FPid then
        Continue;
      { THREAD_QUERY_INFORMATION }
      Thread := OpenThread($40, False, Entry.ThreadID);
      { thread has disappeared on us }
      if Thread = 0 then
        Continue;
      Ok := GetThreadTimes(Thread, TCreate, TExit, TKernel, TUser);
      Code := GetLastError;
      CloseHandle(Thread);
      if not Ok then
        Failed(Code);
      if N = Length(Result) then
        SetLength(Result, N * 2 + 8);
      { User and kernel times are represented as a FILETIME structure which
        contains a 64-bit value representing the number of 100-nanosecond
        intervals }
      Result[N].Id := Entry.ThreadID;
      Result[N].UserTime := Seconds(TUser);
      Result[N].SystemTime := Seconds(TKernel);
      Inc(N);
    until not Thread32Next(Snap, Entry);
    SetLength(Result, N);
  finally
    CloseHandle(Snap);
  end;
end;

procedure TWindowsProcess.SetSuspended(Value: Boolean);
var
  Handle: THandle;
  Answer: LongInt;
begin
  Handle := Open(PROCESS_SUSPEND_RESUME or
    PROCESS_QUERY_LIMITED_INFORMATION);
  if Value then
    Answer := NtSuspendProcess(Handle)
  else
    Answer := NtResumeProcess(Handle);
  CloseHandle(Handle);
  if Answer < 0 then
    FailedNt(Answer);
end;

procedure TWindowsProcess.Suspend;
begin
  SetSuspended(True);
end;

procedure TWindowsProcess.Resume;
begin
  SetSuspended(False);
end;

function TWindowsProcess.Status: string;
var
  Suspended: Boolean;
begin
  ProcInfo(Suspended);
  Result := STATUS_RUNNING;
  if Suspended then
    Result := STATUS_STOPPED;
end;

function TWindowsProcess.NiceGet: Integer;
var
  Handle: THandle;
  Value, Code: DWORD;
begin
  Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
  Value := GetPriorityClass(Handle);
  Code := GetLastError;
  CloseHandle(Handle);
  if Value = 0 then
    Failed(Code);
  Result := Value;
end;

procedure TWindowsProcess.NiceSet(Value: Integer);
var
  Handle: THandle;
  Ok: Boolean;
  Code: DWORD;
begin
  Handle := Open(PROCESS_QUERY_INFORMATION or PROCESS_SET_INFORMATION);
  Ok := SetPriorityClass(Handle, DWORD(Value));
  Code := GetLastError;
  CloseHandle(Handle);
  if not Ok then
    Failed(Code);
end;

function TWindowsProcess.IoNiceGet: TPsIoNice;
var
  Handle: THandle;
  Answer: LongInt;
  Value: DWORD;
begin
  Result := Default(TPsIoNice);
  Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
  Value := 0;
  { ProcessIoPriority }
  Answer := NtQueryInformationProcess(Handle, 33, @Value, SizeOf(Value),
    nil);
  CloseHandle(Handle);
  if Answer < 0 then
    FailedNt(Answer);
  Result.IoClass := Value;
end;

procedure TWindowsProcess.IoNiceSet(IoClass, Value: Integer);
var
  Handle: THandle;
  Answer: LongInt;
  Priority: DWORD;
begin
  { DOWNPORT: raise -> error code }
  if Value > 0 then
    raise EPyTypeError.Create('value argument not accepted on Windows');
  if (IoClass < IOPRIO_VERYLOW) or (IoClass > IOPRIO_HIGH) then
    raise EPyValueError.Create(IntToStr(IoClass) +
      ' is not a valid priority');
  Handle := Open(PROCESS_QUERY_INFORMATION or PROCESS_SET_INFORMATION);
  Priority := IoClass;
  Answer := NtSetInformationProcess(Handle, 33, @Priority,
    SizeOf(Priority));
  CloseHandle(Handle);
  if Answer < 0 then
    FailedNt(Answer);
end;

function TWindowsProcess.IoCounters: TPsIo;
var
  Handle: THandle;
  C: TIoCounts;
  Ok: Boolean;
  Code: DWORD;
begin
  try
    Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
    Ok := GetProcessIoCounters(Handle, C);
    Code := GetLastError;
    CloseHandle(Handle);
    if not Ok then
      Failed(Code);
    Result := Default(TPsIo);
    Result.ReadCount := C.ReadOperationCount;
    Result.WriteCount := C.WriteOperationCount;
    Result.ReadBytes := C.ReadTransferCount;
    Result.WriteBytes := C.WriteTransferCount;
    Result.OtherCount := C.OtherOperationCount;
    Result.OtherBytes := C.OtherTransferCount;
  except
    on E: EPsAccessDenied do
    begin
      NeedInfo;
      Result := FInfo.Io;
    end;
  end;
end;

function BitsToList(Mask: QWord): TIntArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, 64);
  N := 0;
  for I := 0 to 63 do
    if Odd(Mask shr I) then
    begin
      Result[N] := I;
      Inc(N);
    end;
  SetLength(Result, N);
end;

function TWindowsProcess.CpuAffinityGet: TIntArray;
var
  Handle: THandle;
  Mask, SystemMask: PtrUInt;
  Ok: Boolean;
  Code: DWORD;
begin
  Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
  Ok := AskAffinity(Handle, Mask, SystemMask);
  Code := GetLastError;
  CloseHandle(Handle);
  if not Ok then
    Failed(Code);
  Result := BitsToList(Mask);
end;

procedure TWindowsProcess.CpuAffinitySet(const Cpus: TIntArray);
var
  Handle: THandle;
  Mask: PtrUInt;
  I, Count: Integer;
  Ok: Boolean;
  Code: DWORD;
begin
  { DOWNPORT: raise -> error code }
  if Length(Cpus) = 0 then
    raise EPyValueError.Create('invalid argument []');
  { SetProcessAffinityMask() states that ERROR_INVALID_PARAMETER is returned
    for an invalid CPU but this seems not to be true, therefore we check
    CPUs validy beforehand. }
  Count := GetActiveProcessorCount($FFFF);
  for I in Cpus do
    if (I < 0) or (I >= Count) then
      raise EPyValueError.Create('invalid CPU ' + IntToStr(I));
  Mask := 0;
  for I in Cpus do
    if I < SizeOf(Mask) * 8 then
      Mask := Mask or (PtrUInt(1) shl I);
  Handle := Open(PROCESS_QUERY_INFORMATION or PROCESS_SET_INFORMATION);
  Ok := SetAffinity(Handle, Mask);
  Code := GetLastError;
  CloseHandle(Handle);
  if not Ok then
    Failed(Code);
end;

function TWindowsProcess.EligibleCpus: TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, GetActiveProcessorCount($FFFF));
  for I := 0 to High(Result) do
    Result[I] := I;
end;

function TWindowsProcess.NumHandles: Integer;
var
  Handle: THandle;
  Count, Code: DWORD;
  Ok: Boolean;
begin
  try
    Handle := Open(PROCESS_QUERY_LIMITED_INFORMATION);
    Ok := GetProcessHandleCount(Handle, Count);
    Code := GetLastError;
    CloseHandle(Handle);
    if not Ok then
      Failed(Code);
    Result := Count;
  except
    on E: EPsAccessDenied do
    begin
      NeedInfo;
      Result := FInfo.Handles;
    end;
  end;
end;

{ psutil_get_filename, in a thread of its own. It uses only functions of
  Windows and what Data points to, because it may be stopped anywhere }
function NameThread(Data: Pointer): DWORD; stdcall;
var
  Task: PNameTask;
begin
  Task := PNameTask(Data);
  Result := 0;
  Task^.Buffer^.Length := 0;
  Task^.Status := 0;
  { Note: also this is supposed to hang, hence why we do it in here. }
  if GetFileType(Task^.Handle) <> FILE_TYPE_DISK then
    Exit;
  { ObjectNameInformation }
  Task^.Status := NtQueryObject(Task^.Handle, 1, Task^.Buffer, Task^.Size,
    nil);
end;

{ isfile_strict() }
function IsFileStrict(const Path: string; out Refused: Boolean): Boolean;
var
  Attr: DWORD;
begin
  Refused := False;
  Attr := GetFileAttributesW(PWideChar(ToWide(Path)));
  if Attr = INVALID_FILE_ATTRIBUTES then
  begin
    Refused := GetLastError = ERROR_ACCESS_DENIED;
    Exit(False);
  end;
  Result := Attr and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_DEVICE) =
    0;
end;

{ psutil_get_open_files. Filenames come in in native format like:
  "\Device\HarddiskVolume1\Windows\systemew\file.txt"
  Convert the first part in the corresponding drive letter
  (e.g. "C:\") by using Windows's QueryDosDevice() }
function TWindowsProcess.OpenFiles: TPsOpenFileArray;
var
  Process, Copied, Thread: THandle;
  Data: TByteArray;
  Table: PHandleTable;
  Item: PHandleEntry;
  Answer: LongInt;
  Size: SizeInt;
  I: PtrUInt;
  K, N: Integer;
  Task: TNameTask;
  Outcome, Code: DWORD;
  Path: string;
  Refused: Boolean;
  Id: DWORD;
begin
  Result := nil;
  if (FPid = 0) or (FPid = 4) then
    Exit;
  N := 0;
  Task := Default(TNameTask);
  Process := Open(PROCESS_DUP_HANDLE or PROCESS_QUERY_INFORMATION);
  GetMem(Task.Buffer, NAME_BUFFER);
  try
    Task.Size := NAME_BUFFER;
    { psutil_enum_handles }
    Data := nil;
    Size := $10000;
    repeat
      SetLength(Data, Size);
      { SystemExtendedHandleInformation }
      Answer := NtQuerySystemInformation(64, @Data[0], Size, nil);
      if Answer <> STATUS_INFO_LENGTH_MISMATCH then
        Break;
      Size := Size * 2;
      if Size > 256 * 1024 * 1024 then
        RunFailed('SystemExtendedHandleInformation buffer too big');
    until False;
    if Answer < 0 then
      FailedNt(Answer);

    Table := PHandleTable(@Data[0]);
    Item := @Table^.Handles[0];
    I := 0;
    while I < Table^.NumberOfHandles do
    begin
      Inc(I);
      if (Int64(Item^.UniqueProcessId) = FPid) and
        DuplicateHandle(Process, Item^.HandleValue, GetCurrentProcess,
        @Copied, 0, True, DUPLICATE_SAME_ACCESS) then
      begin
        { psutil_threaded_get_filename }
        Task.Handle := Copied;
        Task.Buffer^.Length := 0;
        Thread := CreateThread(nil, 0, @NameThread, @Task, 0, Id);
        if Thread = 0 then
        begin
          Code := GetLastError;
          CloseHandle(Copied);
          Failed(Code);
        end;
        Outcome := WaitForSingleObject(Thread, 100);
        Code := GetLastError;
        if Outcome <> WAIT_OBJECT_0 then
        begin
          TerminateThread(Thread, 0);
          { it stops a moment later }
          WaitForSingleObject(Thread, 1000);
          Task.Status := 0;
          Task.Buffer^.Length := 0;
        end;
        CloseHandle(Thread);
        CloseHandle(Copied);
        if Outcome = WAIT_FAILED then
          Failed(Code);
        if Task.Status < 0 then
          FailedNt(Task.Status);
        if (Task.Buffer^.Length > 0) and (Task.Buffer^.Buffer <> nil) then
        begin
          Path := DosPath(PtrText(Task.Buffer^.Buffer));
          if IsFileStrict(Path, Refused) then
          begin
            K := 0;
            while (K < N) and (Result[K].Path <> Path) do
              Inc(K);
            if K = N then
            begin
              if N = Length(Result) then
                SetLength(Result, N * 2 + 8);
              Result[N].Path := Path;
              Result[N].Fd := -1;
              Inc(N);
            end;
          end
          else if Refused then
            Denied;
        end;
      end;
      Inc(Item);
    end;
    SetLength(Result, N);
  finally
    FreeMem(Task.Buffer);
    CloseHandle(Process);
  end;
end;

{ ---- the connections ---- }

{ __GetExtendedTcpTable and __GetExtendedUdpTable }
function ReadTable(Func: TTcpTableFunc; Family: ULONG; Kind: LongInt;
  const Name: string): TByteArray;
var
  Size, Code: DWORD;
begin
  Result := nil;
  repeat
    Size := 0;
    Func(nil, Size, False, Family, Kind, 0);
    { reserve 25% more space, be sure }
    Size := Size + Size div 4 + 4;
    SetLength(Result, Size);
    Code := Func(@Result[0], Size, False, Family, Kind, 0);
    { ERROR_INSUFFICIENT_BUFFER may happen on heavy load; STATUS_UNSUCCESSFUL
      too }
  until (Code <> ERROR_INSUFFICIENT_BUFFER) and (Code <> $C0000001);
  if Code <> 0 then
    RunFailed(Name + ' failed');
end;

function TcpStatus(State: DWORD): string;
begin
  case State of
    1: Result := CONN_CLOSE;
    2: Result := CONN_LISTEN;
    3: Result := CONN_SYN_SENT;
    4: Result := CONN_SYN_RECV;
    5: Result := CONN_ESTABLISHED;
    6: Result := CONN_FIN_WAIT1;
    7: Result := CONN_FIN_WAIT2;
    8: Result := CONN_CLOSE_WAIT;
    9: Result := CONN_CLOSING;
    10: Result := CONN_LAST_ACK;
    11: Result := CONN_TIME_WAIT;
    12: Result := CONN_DELETE_TCB;
  else
    Result := CONN_NONE;
  end;
end;

{ '' and 0 when both are 0 }
function AddrOf4(Ip, Port: DWORD): TPsAddr;
begin
  Result := Default(TPsAddr);
  if (Ip = 0) and (Port = 0) then
    Exit;
  Result.Ip := IntToStr(Ip and $FF) + '.' + IntToStr((Ip shr 8) and $FF) +
    '.' + IntToStr((Ip shr 16) and $FF) + '.' + IntToStr(Ip shr 24);
  Result.Port := (Port and $FF) shl 8 or (Port shr 8) and $FF;
end;

function TextOf6(const Ip: TIp6): string;
var
  Bytes: TByteArray;
begin
  Bytes := nil;
  SetLength(Bytes, 16);
  Move(Ip, Bytes[0], 16);
  Result := SocketX.InetNtop(PsTypes.AF_INET6, Bytes);
end;

function AddrOf6(const Ip: TIp6; Port: DWORD): TPsAddr;
var
  I: Integer;
  Any: Boolean;
begin
  Result := Default(TPsAddr);
  Any := Port <> 0;
  for I := 0 to 15 do
    if Ip[I] <> 0 then
      Any := True;
  if not Any then
    Exit;
  Result.Ip := TextOf6(Ip);
  Result.Port := (Port and $FF) shl 8 or (Port shr 8) and $FF;
end;

{ net_connections(). A Pid of -1 is every process }
function Connections(const Kind: string; APid: Int64): TPsConnectionArray;
var
  Inet4, Inet6, Unix_, Stream, Dgram: Boolean;
  Data: TByteArray;
  Count: Integer;

  procedure Add(Family, Sort: Integer; const LAddr, RAddr: TPsAddr;
    const Status: string; Owner: DWORD);
  var
    Item: TPsConnection;
  begin
    if (APid <> -1) and (Owner <> APid) then
      Exit;
    Item := Default(TPsConnection);
    Item.Fd := -1;
    Item.Family := Family;
    Item.Kind := Sort;
    Item.LAddr := LAddr;
    Item.RAddr := RAddr;
    Item.Status := Status;
    Item.Pid := -1;
    if APid = -1 then
      Item.Pid := Owner;
    PsTypes.AddConnection(Result, Item);
  end;

var
  I: Integer;
  Tcp: PTcpRow;
  Tcp6: PTcp6Row;
  Udp: PUdpRow;
  Udp6: PUdp6Row;
  Here, There, Nowhere: TPsAddr;
begin
  Result := nil;
  PsTypes.ConnKind(Kind, Inet4, Inet6, Unix_, Stream, Dgram);
  Nowhere := Default(TPsAddr);
  { TCP_TABLE_OWNER_PID_ALL }
  if Inet4 and Stream then
  begin
    Data := ReadTable(@GetExtendedTcpTable, 2, 5, 'GetExtendedTcpTable');
    Count := PDWORD(@Data[0])^;
    Tcp := PTcpRow(@Data[4]);
    for I := 1 to Count do
    begin
      { On Windows <= XP, remote addr is filled even if socket is in LISTEN
        mode in which case we just ignore it. }
      Here := AddrOf4(Tcp^.LocalAddr, Tcp^.LocalPort);
      There := Nowhere;
      if Tcp^.State <> 2 then
        There := AddrOf4(Tcp^.RemoteAddr, Tcp^.RemotePort);
      Add(PsTypes.AF_INET, PsTypes.SOCK_STREAM, Here, There,
        TcpStatus(Tcp^.State), Tcp^.OwningPid);
      Inc(Tcp);
    end;
  end;
  if Inet6 and Stream then
  begin
    Data := ReadTable(@GetExtendedTcpTable, 23, 5, 'GetExtendedTcpTable');
    Count := PDWORD(@Data[0])^;
    Tcp6 := PTcp6Row(@Data[4]);
    for I := 1 to Count do
    begin
      Here := AddrOf6(Tcp6^.LocalAddr, Tcp6^.LocalPort);
      There := Nowhere;
      if Tcp6^.State <> 2 then
        There := AddrOf6(Tcp6^.RemoteAddr, Tcp6^.RemotePort);
      Add(PsTypes.AF_INET6, PsTypes.SOCK_STREAM, Here, There,
        TcpStatus(Tcp6^.State), Tcp6^.OwningPid);
      Inc(Tcp6);
    end;
  end;
  { UDP_TABLE_OWNER_PID }
  if Inet4 and Dgram then
  begin
    Data := ReadTable(@GetExtendedUdpTable, 2, 1, 'GetExtendedUdpTable');
    Count := PDWORD(@Data[0])^;
    Udp := PUdpRow(@Data[4]);
    for I := 1 to Count do
    begin
      Here := AddrOf4(Udp^.LocalAddr, Udp^.LocalPort);
      Add(PsTypes.AF_INET, PsTypes.SOCK_DGRAM, Here, Nowhere, CONN_NONE,
        Udp^.OwningPid);
      Inc(Udp);
    end;
  end;
  if Inet6 and Dgram then
  begin
    Data := ReadTable(@GetExtendedUdpTable, 23, 1, 'GetExtendedUdpTable');
    Count := PDWORD(@Data[0])^;
    Udp6 := PUdp6Row(@Data[4]);
    for I := 1 to Count do
    begin
      Here := AddrOf6(Udp6^.LocalAddr, Udp6^.LocalPort);
      Add(PsTypes.AF_INET6, PsTypes.SOCK_DGRAM, Here, Nowhere, CONN_NONE,
        Udp6^.OwningPid);
      Inc(Udp6);
    end;
  end;
end;

function TWindowsProcess.NetConnections(const Kind: string):
  TPsConnectionArray;
begin
  MustRun;
  Result := Connections(Kind, FPid);
end;

function TWindowsPlatform.NetConnections(const Kind: string):
  TPsConnectionArray;
begin
  Result := Connections(Kind, -1);
end;

{ ---- processes ---- }

function TWindowsPlatform.NewProcess(APid: Int64): TPsProcessPart;
begin
  Result := TWindowsProcess.Create(APid);
end;

function TWindowsPlatform.Pids: TInt64Array;
begin
  Result := AllPids;
end;

function TWindowsPlatform.PidExists(APid: Int64): Boolean;
begin
  Result := PidIsRunning(APid);
end;

{ Return a (pid, ppid) list for all processes of the system }
function TWindowsPlatform.PpidMap: TPsPidPairArray;
var
  Snap: THandle;
  Entry: TProcessEntry;
  N: Integer;
begin
  Result := nil;
  { TH32CS_SNAPPROCESS }
  Snap := CreateToolhelp32Snapshot(2, 0);
  if Snap = INVALID_HANDLE_VALUE then
    OsFailed(GetLastError);
  N := 0;
  Entry := Default(TProcessEntry);
  Entry.dwSize := SizeOf(Entry);
  if Process32FirstW(Snap, Entry) then
    repeat
      if N = Length(Result) then
        SetLength(Result, N * 2 + 64);
      Result[N].Pid := Entry.ProcessID;
      Result[N].Ppid := Entry.ParentProcessID;
      Inc(N);
    until not Process32NextW(Snap, Entry);
  CloseHandle(Snap);
  SetLength(Result, N);
end;

{ ---- memory ---- }

{ psutil_virtual_mem }
procedure ReadMemory(out TotalPhys, AvailPhys, TotalSys: Int64);
var
  Info: TPerformanceInfo;
begin
  if not GetPerformanceInfo(Info, SizeOf(Info)) then
    OsFailed(GetLastError);
  { values are size_t, widen (if needed) to long long }
  TotalPhys := Int64(Info.PhysicalTotal) * Info.PageSize;
  AvailPhys := Int64(Info.PhysicalAvailable) * Info.PageSize;
  TotalSys := Int64(Info.CommitLimit) * Info.PageSize;
end;

{ System virtual memory. }
function TWindowsPlatform.VirtualMemory: TPsVirtualMemory;
var
  Total, Avail, Sys: Int64;
begin
  ReadMemory(Total, Avail, Sys);
  Result := Default(TPsVirtualMemory);
  Result.Total := Total;
  Result.Available := Avail;
  Result.Free := Avail;
  Result.Used := Total - Avail;
  Result.Percent := PsTypes.UsagePercent(Total - Avail, Total);
end;

const
  PDH_FMT_DOUBLE = $200;

{ psutil_swap_percent. The value of the counter }
function PagingFilePercent: Double;
var
  Query, Counter: THandle;
  Value: TPdhValue;
  Code: LongInt;
begin
  if PdhOpenQueryW(nil, 0, Query) <> 0 then
    RunFailed('PdhOpenQueryW failed');
  Code := PdhAddEnglishCounterW(Query,
    PWideChar(UnicodeString('\Paging File(_Total)\% Usage')), 0, Counter);
  if Code <> 0 then
  begin
    PdhCloseQuery(Query);
    RunFailed('PdhAddEnglishCounterW failed. Performance counters may be ' +
      'disabled.');
  end;
  { swap percent is assumed to be 0 when the counters cannot be read: this
    occurs when there is no swap file }
  Result := 0;
  if PdhCollectQueryData(Query) = 0 then
  begin
    Code := PdhGetFormattedCounterValue(Counter, PDH_FMT_DOUBLE, nil,
      Value);
    if Code <> 0 then
    begin
      PdhCloseQuery(Query);
      RunFailed('PdhGetFormattedCounterValue failed');
    end;
    Result := Value.DoubleValue;
  end;
  PdhRemoveCounter(Counter);
  PdhCloseQuery(Query);
end;

{ Swap system memory as a (total, used, free, sin, sout) tuple. }
function TWindowsPlatform.SwapMemory: TPsSwapMemory;
var
  Phys, Avail, Sys: Int64;
  Percent: Double;
begin
  ReadMemory(Phys, Avail, Sys);
  Result := Default(TPsSwapMemory);
  { system memory (commit total/limit) is the sum of physical and swap thus
    physical memory values need to be subtracted to get swap values }
  Result.Total := Sys - Phys;
  { commit total is incremented immediately (decrementing free_system) while
    the corresponding free physical value is not decremented until pages are
    accessed, so we can't use free system memory for swap. instead, we
    calculate page file usage based on performance counter }
  if Result.Total > 0 then
  begin
    Percent := PagingFilePercent;
    Result.Used := Trunc(0.01 * Percent * Result.Total);
    Result.Percent := PsTypes.RoundTo(Percent, 1);
  end;
  Result.Free := Result.Total - Result.Used;
end;

{ ---- the processor ---- }

type
  TProcessorTimesArray = array of TProcessorTimes;

function CpuNumber: Integer;
begin
  { ALL_PROCESSOR_GROUPS }
  Result := GetActiveProcessorCount($FFFF);
  if Result = 0 then
    OsFailed(GetLastError);
end;

function ReadProcessorTimes: TProcessorTimesArray;
var
  Answer: LongInt;
begin
  Result := nil;
  SetLength(Result, CpuNumber);
  { SystemProcessorPerformanceInformation }
  Answer := NtQuerySystemInformation(8, @Result[0],
    Length(Result) * SizeOf(TProcessorTimes), nil);
  if Answer < 0 then
    NtFailed(Answer);
end;

{ Return system per-CPU times as a list of named tuples. }
function TWindowsPlatform.PerCpuTimes: TPsCpuTimesArray;
var
  T: TProcessorTimesArray;
  I: Integer;
begin
  T := ReadProcessorTimes;
  Result := nil;
  SetLength(Result, Length(T));
  for I := 0 to High(T) do
  begin
    Result[I].User := Seconds(T[I].UserTime);
    Result[I].Idle := Seconds(T[I].IdleTime);
    Result[I].Interrupt := Seconds(T[I].InterruptTime);
    Result[I].Dpc := Seconds(T[I].DpcTime);
    { kernel time includes idle time on windows; we return only busy kernel
      time subtracting idle time from kernel time }
    Result[I].System := Seconds(T[I].KernelTime) - Result[I].Idle;
  end;
end;

{ Return system CPU times as a named tuple. }
function TWindowsPlatform.CpuTimes: TPsCpuTimes;
var
  Idle, Kernel, User: TFileTime;
  T: TPsCpuTimes;
begin
  Result := Default(TPsCpuTimes);
  if not GetSystemTimes(Idle, Kernel, User) then
    OsFailed(GetLastError);
  Result.Idle := Seconds(Idle);
  Result.User := Seconds(User);
  Result.System := Seconds(Kernel) - Result.Idle;
  { Internally, GetSystemTimes() is used, and it doesn't return interrupt
    and dpc times. cext.per_cpu_times() does, so we rely on it to get those
    only. }
  for T in PerCpuTimes do
  begin
    Result.Interrupt := Result.Interrupt + T.Interrupt;
    Result.Dpc := Result.Dpc + T.Dpc;
  end;
end;

{ Return the number of logical CPUs in the system. }
function TWindowsPlatform.CpuCountLogical: Integer;
begin
  Result := GetActiveProcessorCount($FFFF);
end;

{ Return the number of CPU cores in the system. }
function TWindowsPlatform.CpuCountCores: Integer;
var
  Data: TByteArray;
  Size, At: DWORD;
begin
  Result := 0;
  Data := nil;
  Size := 0;
  { RelationAll }
  while not GetLogicalProcessorInformationEx($FFFF, Pointer(Data), Size) do
  begin
    if GetLastError <> ERROR_INSUFFICIENT_BUFFER then
      Exit;
    SetLength(Data, Size);
  end;
  At := 0;
  while At + 8 <= Size do
  begin
    { RelationProcessorCore }
    if PDWORD(@Data[At])^ = 0 then
      Inc(Result);
    { it begins with the kind and the size }
    if PDWORD(@Data[At + 4])^ = 0 then
      Break;
    At := At + PDWORD(@Data[At + 4])^;
  end;
end;

{ Return CPU statistics. }
function TWindowsPlatform.CpuStats: TPsCpuStats;
var
  Performance: array[0..1023] of DWORD;
  Interrupts: array of TInterruptInfo;
  T: TProcessorTimes;
  Answer: LongInt;
begin
  Result := Default(TPsCpuStats);
  { syscalls / ctx switches; SystemPerformanceInformation }
  FillChar(Performance, SizeOf(Performance), 0);
  Answer := NtQuerySystemInformation(2, @Performance, SizeOf(Performance),
    nil);
  if Answer < 0 then
    NtFailed(Answer);
  { SystemInterruptInformation: the DPCs, which psutil reads and leaves out }
  Interrupts := nil;
  SetLength(Interrupts, CpuNumber);
  Answer := NtQuerySystemInformation(23, @Interrupts[0],
    Length(Interrupts) * SizeOf(TInterruptInfo), nil);
  if Answer < 0 then
    NtFailed(Answer);
  { retrieve interrupts }
  for T in ReadProcessorTimes do
    Result.Interrupts := (Result.Interrupts + T.InterruptCount) and
      $FFFFFFFF;
  { ContextSwitches and SystemCalls, after 4 numbers of 8 bytes and 66 and 69
    of 4 bytes }
  Result.CtxSwitches := Performance[74];
  Result.Syscalls := Performance[77];
end;

{ Return CPU frequency. On Windows per-cpu frequency is not supported. }
function TWindowsPlatform.CpuFreq: TPsCpuFreqArray;
var
  Info: array of TPowerInfo;
begin
  Info := nil;
  SetLength(Info, CpuNumber);
  { ProcessorInformation }
  if CallNtPowerInformation(11, nil, 0, @Info[0],
    Length(Info) * SizeOf(TPowerInfo)) <> 0 then
    RunFailed('CallNtPowerInformation syscall failed');
  Result := nil;
  SetLength(Result, 1);
  Result[0].Current := Info[0].CurrentMhz;
  Result[0].Max := Info[0].MaxMhz;
end;

{ ---- the load averages ---- }

var
  LoadLock: TRTLCriticalSection;
  Load1Value, Load5Value, Load15Value: Double;

{ LoadAvgCallback, which a thread of Windows calls every 5 seconds }
procedure LoadCallback(Counter: Pointer; TimedOut: ByteBool); stdcall;
var
  Value: TPdhValue;
  Current: Double;
begin
  if TimedOut or (PdhGetFormattedCounterValue(THandle(Counter),
    PDH_FMT_DOUBLE, nil, Value) <> 0) then
    Exit;
  Current := Value.DoubleValue;
  Windows.EnterCriticalSection(LoadLock);
  Load1Value := Load1Value * LOADAVG_FACTOR_1F +
    Current * (1.0 - LOADAVG_FACTOR_1F);
  Load5Value := Load5Value * LOADAVG_FACTOR_5F +
    Current * (1.0 - LOADAVG_FACTOR_5F);
  Load15Value := Load15Value * LOADAVG_FACTOR_15F +
    Current * (1.0 - LOADAVG_FACTOR_15F);
  Windows.LeaveCriticalSection(LoadLock);
end;

{ psutil_init_loadavg_counter }
procedure StartLoadCounter;
var
  Query, Counter, Event, Wait: THandle;
begin
  if PdhOpenQueryW(nil, 0, Query) <> 0 then
    RunFailed('PdhOpenQueryW failed');
  if PdhAddEnglishCounterW(Query,
    PWideChar(UnicodeString('\System\Processor Queue Length')), 0, Counter)
    <> 0 then
  begin
    PdhCloseQuery(Query);
    RunFailed('PdhAddEnglishCounterW failed. Performance counters may be ' +
      'disabled.');
  end;
  Event := CreateEventW(nil, False, False, nil);
  if Event = 0 then
    OsFailed(GetLastError);
  if PdhCollectQueryDataEx(Query, SAMPLING_INTERVAL, Event) <> 0 then
    RunFailed('PdhCollectQueryDataEx failed');
  if not RegisterWaitForSingleObject(Wait, Event, @LoadCallback,
    Pointer(Counter), INFINITE, 0) then
    OsFailed(GetLastError);
end;

{ Return the number of processes in the system run queue averaged over the
  last 1, 5, and 15 minutes respectively as a tuple. The first call starts
  the counting, so the numbers are 0 for the first 5 seconds. }
procedure TWindowsPlatform.GetLoadAvg(out Load1, Load5, Load15: Double);
begin
  if not FLoadStarted then
  begin
    StartLoadCounter;
    FLoadStarted := True;
  end;
  Windows.EnterCriticalSection(LoadLock);
  Load1 := Load1Value;
  Load5 := Load5Value;
  Load15 := Load15Value;
  Windows.LeaveCriticalSection(LoadLock);
  Load1 := PsTypes.RoundTo(Load1, 2);
  Load5 := PsTypes.RoundTo(Load5, 2);
  Load15 := PsTypes.RoundTo(Load15, 2);
end;

{ ---- disks ---- }

function TWindowsPlatform.DiskUsage(const Path: string): TPsDiskUsage;
var
  Avail, Total, Unused: QWord;
begin
  Result := Default(TPsDiskUsage);
  { DOWNPORT: raise -> error code }
  if not DiskFreeSpace(PWideChar(ToWide(Path)), Avail, Total, Unused) then
    raise PyErrors.PyWindowsError(LongInt(GetLastError),
      StringX.PythonReprStr(Path));
  Result.Total := Total;
  Result.Free := Unused;
  Result.Used := Total - Unused;
  Result.Percent := PsTypes.UsagePercent(Result.Used, Result.Total);
end;

{ psutil_get_drive_type }
function DriveKind(Kind: UINT): string;
begin
  case Kind of
    DRIVE_FIXED: Result := 'fixed';
    DRIVE_CDROM: Result := 'cdrom';
    DRIVE_REMOVABLE: Result := 'removable';
    DRIVE_UNKNOWN: Result := 'unknown';
    DRIVE_NO_ROOT_DIR: Result := 'unmounted';
    DRIVE_REMOTE: Result := 'remote';
    DRIVE_RAMDISK: Result := 'ramdisk';
  else
    Result := '?';
  end;
end;

{ Return disk partitions. }
function TWindowsPlatform.DiskPartitions(All: Boolean): TPsDiskPartArray;

  procedure Add(const Device, MountPoint, FsType, Opts: string);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Device := Device;
    Result[High(Result)].MountPoint := MountPoint;
    Result[High(Result)].FsType := FsType;
    Result[High(Result)].Opts := Opts;
  end;

var
  Drives: array[0..259] of WideChar;
  FsName, Mount: array[0..MAX_PATH] of WideChar;
  Drive: PWideChar;
  OldMode: UINT;
  Kind: UINT;
  Flags, Longest: DWORD;
  Opts, Root: string;
  Find: THandle;
begin
  Result := nil;
  { avoid to visualize a message box in case something goes wrong
    see https://github.com/giampaolo/psutil/issues/264 }
  OldMode := SetErrorMode(SEM_FAILCRITICALERRORS);
  try
    FillChar(Drives, SizeOf(Drives), 0);
    if GetLogicalDriveStringsW(254, @Drives[0]) = 0 then
      OsFailed(GetLastError);
    Drive := @Drives[0];
    while Drive^ <> #0 do
    begin
      Root := PtrText(Drive);
      Kind := GetDriveTypeW(Drive);
      { by default we only show hard drives and cd-roms. floppy disks are
        skipped, because reading them takes long }
      if not All and ((Kind = DRIVE_UNKNOWN) or (Kind = DRIVE_NO_ROOT_DIR)
        or (Kind = DRIVE_REMOTE) or (Kind = DRIVE_RAMDISK) or
        ((Kind = DRIVE_REMOVABLE) and (Root = 'A:\'))) then
      begin
        Inc(Drive, StrLen(Drive) + 1);
        Continue;
      end;
      Opts := '';
      FsName[0] := #0;
      Flags := 0;
      Longest := 0;
      { We might get here in case of a floppy hard drive, in which case the
        error is (21, "device not ready"). Let's pretend it didn't happen as
        we already have the drive name and type ('removable'). }
      if GetVolumeInformationW(Drive, nil, 0, nil, Longest, Flags,
        @FsName[0], MAX_PATH) then
      begin
        Opts := 'rw';
        if Flags and FILE_READ_ONLY_VOLUME <> 0 then
          Opts := 'ro';
        if Flags and FILE_VOLUME_IS_COMPRESSED <> 0 then
          Opts := Opts + ',compressed';
        if Flags and FILE_READ_ONLY_VOLUME <> 0 then
          Opts := Opts + ',readonly';
        { Check for mount points on this volume and add/get info (checks first
          to know if we can even have mount points) }
        if Flags and FILE_SUPPORTS_REPARSE_POINTS <> 0 then
        begin
          Find := FindFirstVolumeMountPointW(Drive, @Mount[0], MAX_PATH);
          if Find <> INVALID_HANDLE_VALUE then
          begin
            repeat
              Add(Root, Root + PtrText(@Mount[0]), PtrText(@FsName[0]),
                Opts);
            until not FindNextVolumeMountPointW(Find, @Mount[0], MAX_PATH);
            FindVolumeMountPointClose(Find);
          end;
        end;
        Opts := Opts + ',';
      end;
      Add(Root, Root, PtrText(@FsName[0]), Opts + DriveKind(Kind));
      Inc(Drive, StrLen(Drive) + 1);
    end;
  finally
    SetErrorMode(OldMode);
  end;
end;

{ Return a list with the counters of the physical disks: PhysicalDrive0 and
  so on }
function TWindowsPlatform.DiskIoCounters(PerDisk: Boolean):
  TPsCountersArray;
const
  IOCTL_DISK_PERFORMANCE = $70020;
var
  Number: Integer;
  Handle: THandle;
  Name: string;
  Data: array[0..15] of TDiskPerformance;
  Size, Code: DWORD;
  Ok: Boolean;
  N: Integer;
begin
  Result := nil;
  { Apparently there's no way to figure out how many times we have to iterate
    in order to find valid drives. Let's assume 32, which is higher than 26,
    the number of letters in the alphabet (from A:\ to Z:\). }
  for Number := 0 to 32 do
  begin
    Name := 'PhysicalDrive' + IntToStr(Number);
    Handle := CreateFileW(PWideChar(ToWide('\\.\' + Name)), 0,
      FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
    if Handle = INVALID_HANDLE_VALUE then
      Continue;
    { DeviceIoControl() sucks! }
    FillChar(Data, SizeOf(Data), 0);
    Size := 0;
    Ok := DeviceIoControl(Handle, IOCTL_DISK_PERFORMANCE, nil, 0, @Data,
      SizeOf(Data), Size, nil);
    Code := GetLastError;
    CloseHandle(Handle);
    if not Ok then
    begin
      { this happens for PhysicalDrive1 on virtual machines: there are no
        counters }
      if (Code = ERROR_INVALID_FUNCTION) or (Code = ERROR_NOT_SUPPORTED) then
        Continue;
      OsFailed(Code);
    end;
    N := Length(Result);
    SetLength(Result, N + 1);
    Result[N].Name := Name;
    Result[N].Values := TInt64Array.Create(Data[0].ReadCount,
      Data[0].WriteCount, Data[0].BytesRead, Data[0].BytesWritten,
      { convert to ms }
      Data[0].ReadTime div 10000, Data[0].WriteTime div 10000);
  end;
end;

{ ---- the network ---- }

{ psutil_get_nic_addresses }
function ReadAdapters: TByteArray;
var
  Size: ULONG;
  Code: ULONG;
begin
  Result := nil;
  Size := 0;
  Code := GetAdaptersAddresses(0, 0, nil, nil, Size);
  { ERROR_NO_DATA: no card at all }
  if Code = 232 then
    Exit;
  repeat
    if Code <> ERROR_BUFFER_OVERFLOW then
      RunFailed('GetAdaptersAddresses() syscall failed.');
    SetLength(Result, Size + 16);
    Size := Length(Result);
    Code := GetAdaptersAddresses(0, 0, nil, PAdapter(@Result[0]), Size);
  until Code = 0;
end;

function TWindowsPlatform.NetIoCounters: TPsCountersArray;
var
  Data: TByteArray;
  A: PAdapter;
  Row: TIfRow2;
  Name: string;
  N, K: Integer;
begin
  Result := nil;
  Data := ReadAdapters;
  A := PAdapter(Pointer(Data));
  while A <> nil do
  begin
    { GetIfEntry2 is available on Windows Vista and later }
    Row := Default(TIfRow2);
    Row.InterfaceIndex := A^.IfIndex;
    if GetIfEntry2(Row) <> 0 then
      RunFailed('GetIfEntry2() syscall failed for interface ' +
        IntToStr(A^.IfIndex));
    Name := PtrText(A^.FriendlyName);
    { a name that comes again replaces the first one, as in a dict }
    N := Length(Result);
    for K := 0 to High(Result) do
      if Result[K].Name = Name then
        N := K;
    if N = Length(Result) then
      SetLength(Result, N + 1);
    Result[N].Name := Name;
    Result[N].Values := TInt64Array.Create(Row.OutOctets, Row.InOctets,
      Row.OutUcastPkts + Row.OutNUcastPkts,
      Row.InUcastPkts + Row.InNUcastPkts, Row.InErrors, Row.OutErrors,
      Row.InDiscards, Row.OutDiscards);
    A := A^.Next;
  end;
end;

{ psutil_net_if_addrs }
function TWindowsPlatform.NetIfAddrs: TPsNicAddrArray;
var
  Data: TByteArray;
  A: PAdapter;
  U: PUnicastAddress;
  Name, Address, Mask: string;
  I, Family: Integer;
  Bits: QWord;
  Ip: TIp6;

  procedure Add;
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Name := Name;
    Result[High(Result)].Family := Family;
    Result[High(Result)].Address := Address;
    Result[High(Result)].Netmask := Mask;
  end;

begin
  Result := nil;
  Data := ReadAdapters;
  A := PAdapter(Pointer(Data));
  while A <> nil do
  begin
    Name := PtrText(A^.FriendlyName);
    { MAC address }
    if A^.PhysicalAddressLength <> 0 then
    begin
      Address := '';
      for I := 0 to Min(A^.PhysicalAddressLength, 8) - 1 do
      begin
        if I > 0 then
          Address := Address + '-';
        Address := Address + HexStr(A^.PhysicalAddress[I], 2);
      end;
      Mask := '';
      Family := AF_LINK;
      Add;
    end;
    { find out the IP address associated with the NIC }
    U := A^.FirstUnicastAddress;
    while U <> nil do
    begin
      Family := PWord(U^.Address.Sockaddr)^;
      if Family = 2 then
      begin
        Address := AddrOf4(PDWORD(U^.Address.Sockaddr + 4)^, 1).Ip;
        { ConvertLengthToIpv4Mask }
        Mask := '';
        if U^.OnLinkPrefixLength <= 32 then
        begin
          Bits := QWord($FFFFFFFF) shl (32 - U^.OnLinkPrefixLength);
          Mask := IntToStr((Bits shr 24) and $FF) + '.' +
            IntToStr((Bits shr 16) and $FF) + '.' +
            IntToStr((Bits shr 8) and $FF) + '.' + IntToStr(Bits and $FF);
        end;
        Family := PsTypes.AF_INET;
        Add;
      end
      else if Family = 23 then
      begin
        Move((U^.Address.Sockaddr + 8)^, Ip, 16);
        Address := TextOf6(Ip);
        Mask := '';
        Family := PsTypes.AF_INET6;
        Add;
      end;
      U := U^.Next;
    end;
    A := A^.Next;
  end;
end;

{ Provides stats about NIC interfaces installed on the system.
  TODO: get 'duplex' (currently it's hard coded to '2', aka 'full duplex') }
function TWindowsPlatform.NetIfStats: TPsNicStatsArray;
var
  Data, Table: TByteArray;
  A: PAdapter;
  Row: PIfRow;
  Size, Code: ULONG;
  I, N, K: Integer;
  Descr: AnsiString;
  Name: string;
begin
  Result := nil;
  Data := ReadAdapters;
  Table := nil;
  Size := 0;
  repeat
    SetLength(Table, Size + 4);
    Size := Length(Table);
    { Make a second call to GetIfTable to get the actual data we want. }
    Code := GetIfTable(@Table[0], Size, False);
  until Code <> ERROR_INSUFFICIENT_BUFFER;
  if Code <> 0 then
    RunFailed('GetIfTable() syscall failed');
  Row := PIfRow(@Table[4]);
  for I := 1 to PDWORD(@Table[0])^ do
  begin
    { GetIfTable is not able to give us NIC with "friendly names" so we
      determine them via GetAdapterAddresses() which provides friendly names
      *and* descriptions and find the ones that match. }
    A := PAdapter(Pointer(Data));
    while A <> nil do
    begin
      { a description of 256 characters has no #0 }
      SetString(Descr, PChar(@Row^.bDescr[0]),
        IndexByte(Row^.bDescr[0], SizeOf(Row^.bDescr), 0));
      if Descr = AnsiString(UnicodeString(A^.Description)) then
        Break;
      A := A^.Next;
    end;
    { Name not found means GetAdapterAddresses() doesn't list this NIC, only
      GetIfTable, meaning it's not really a NIC interface so we skip it. }
    if A <> nil then
    begin
      Name := PtrText(A^.FriendlyName);
      N := Length(Result);
      for K := 0 to High(Result) do
        if Result[K].Name = Name then
          N := K;
      if N = Length(Result) then
        SetLength(Result, N + 1);
      Result[N].Name := Name;
      { is up? MIB_IF_OPER_STATUS_CONNECTED, MIB_IF_OPER_STATUS_OPERATIONAL }
      Result[N].IsUp := (Row^.dwOperStatus in [4, 5]) and
        (Row^.dwAdminStatus = 1);
      { there's no way to know duplex so let's assume 'full' }
      Result[N].Duplex := NIC_DUPLEX_FULL;
      { expressed in bytes, we want Mb }
      Result[N].Speed := Row^.dwSpeed div 1000000;
      Result[N].Mtu := Row^.dwMtu;
    end;
    Inc(Row);
  end;
end;

{ ---- sensors ---- }

type
  TPowerStatus = record
    ACLineStatus, BatteryFlag, BatteryLifePercent, SystemStatusFlag: Byte;
    BatteryLifeTime, BatteryFullLifeTime: DWORD;
  end;

function AskPower(out Status: TPowerStatus): BOOL; stdcall;
  external 'kernel32.dll' name 'GetSystemPowerStatus';

{ Return battery information. False is None. }
function TWindowsPlatform.SensorsBattery(out Battery: TPsBattery): Boolean;
var
  S: TPowerStatus;
begin
  Battery := Default(TPsBattery);
  { For constants meaning see:
    https://msdn.microsoft.com/en-us/library/windows/desktop/
        aa373232(v=vs.85).aspx }
  if not AskPower(S) then
    OsFailed(GetLastError);
  { no battery }
  if S.BatteryFlag and 128 <> 0 then
    Exit(False);
  Battery.Percent := S.BatteryLifePercent;
  Battery.HasPowerPlugged := True;
  Battery.PowerPlugged := S.ACLineStatus = 1;
  if Battery.PowerPlugged or (S.BatteryFlag and 8 <> 0) then
    Battery.SecsLeft := POWER_TIME_UNLIMITED
  else if S.BatteryLifeTime = High(DWORD) then
    Battery.SecsLeft := POWER_TIME_UNKNOWN
  else
    Battery.SecsLeft := S.BatteryLifeTime;
  Result := True;
end;

{ ---- other things ---- }

type
  TInterruptTime = procedure(out Time: QWord); stdcall;

{ psutil_uptime: Return the number of seconds passed since boot. This is a
  monotonic timer, unaffected by system clock updates. On Windows 7+ it also
  includes the time spent during suspend / hibernate. }
function Uptime: Double;
var
  Ask: TInterruptTime;
  Time: QWord;
begin
  Pointer(Ask) := GetProcAddress(GetModuleHandleW('kernelbase.dll'),
    'QueryInterruptTime');
  if Pointer(Ask) <> nil then
  begin
    Ask(Time);
    Result := Int64(Time) / 10000000.0;
  end
  else
    { Windows 7 }
    Result := Int64(GetTickCount64) / 1000.0;
end;

{ The system boot time expressed in seconds since the epoch. This also
  includes the time spent during hybernate / suspend. }
function TWindowsPlatform.BootTime: Double;
begin
  { This dirty hack is to adjust the precision of the returned value which
    may have a 1 second fluctuation, see:
    https://github.com/giampaolo/psutil/issues/1007 }
  Result := TimeX.PyTime - Uptime;
  if Abs(Result - FLastBootTime) <= 1 then
    Exit(FLastBootTime);
  FLastBootTime := Result;
end;

{ Return currently connected users as a list of namedtuples. }
function TWindowsPlatform.Users: TPsUserArray;
var
  Sessions, S: PSessionInfo;
  Count, I, Bytes: DWORD;
  Buffer: Pointer;
  Address: PByte;
  Name, Host: string;
  N: Integer;

  { DOWNPORT: raise -> error code }
  procedure Ask(InfoClass: LongInt);
  begin
    Buffer := nil;
    Bytes := 0;
    if not WTSQuerySessionInformationW(0, S^.SessionId, InfoClass, Buffer,
      Bytes) then
      OsFailed(GetLastError);
  end;

begin
  Result := nil;
  if not WTSEnumerateSessionsW(0, 0, 1, Sessions, Count) then
  begin
    { On Windows Nano server, the Wtsapi32 API can be present, but
      WTSEnumerateSessionsW always fails }
    if GetLastError = ERROR_CALL_NOT_IMPLEMENTED then
      Exit;
    OsFailed(GetLastError);
  end;
  try
    S := Sessions;
    I := 0;
    while I < Count do
    begin
      { username: WTSUserName }
      Ask(5);
      Name := PtrText(Buffer);
      WTSFreeMemory(Buffer);
      if Bytes > 2 then
      begin
        { address: WTSClientAddress. A family of 4 bytes and 20 bytes }
        Ask(14);
        Address := Buffer;
        Host := '';
        if PDWORD(Address)^ = 2 then
          Host := IntToStr(Address[6]) + '.' + IntToStr(Address[7]) + '.' +
            IntToStr(Address[8]) + '.' + IntToStr(Address[9]);
        WTSFreeMemory(Buffer);
        { login time: WTSSessionInfo }
        Ask(24);
        N := Length(Result);
        SetLength(Result, N + 1);
        Result[N].Name := Name;
        Result[N].Host := Host;
        Result[N].Started := UnixTime(PWtsInfo(Buffer)^.ConnectTime);
        Result[N].Pid := -1;
        WTSFreeMemory(Buffer);
      end;
      Inc(S);
      Inc(I);
    end;
  finally
    WTSFreeMemory(Sessions);
  end;
end;

{ ---- services ---- }

const
  SC_MANAGER_ENUMERATE = 4;
  SERVICE_CONFIG_QUERY = 1;
  SERVICE_STATUS_QUERY = 4;
  ERROR_MUI_FILE_NOT_FOUND = 15100;

{ _wrap_exceptions: Ctx manager which translates bare OSError and
  WindowsError exceptions into NoSuchProcess and AccessDenied. }
procedure TWinService.Failed(Code: DWORD);
begin
  { DOWNPORT: raise -> error code }
  if IsPermission(Code) then
    raise EPsAccessDenied.Create(-1, FName, 'service ' +
      StringX.PythonReprStr(FName) +
      ' is not querable (not enough privileges)');
  { ERROR_INVALID_NAME, ERROR_SERVICE_DOES_NOT_EXIST }
  if (Code = 123) or (Code = 1060) then
    raise EPsNoSuchProcess.Create(-1, FName, 'service ' +
      StringX.PythonReprStr(FName) + ' does not exist');
  raise PyErrors.PyWindowsError(LongInt(Code));
end;

{ psutil_get_service_handler }
function TWinService.Open(Access: DWORD): THandle;
var
  Manager: THandle;
  Code: DWORD;
begin
  Manager := OpenSCManagerW(nil, nil, SC_MANAGER_ENUMERATE);
  if Manager = 0 then
    Failed(GetLastError);
  Result := OpenServiceW(Manager, PWideChar(ToWide(FName)), Access);
  Code := GetLastError;
  CloseServiceHandle(Manager);
  if Result = 0 then
    Failed(Code);
end;

procedure TWinService.QueryConfig(out ADisplayName, ABinPath, AUsername,
  AStartType: string);
var
  Service: THandle;
  Size, Code: DWORD;
  Data: TByteArray;
  Config: PServiceConfig;
begin
  Service := Open(SERVICE_CONFIG_QUERY);
  try
    Data := nil;
    Size := 0;
    { First call to QueryServiceConfigW() is necessary to get the right
      size. }
    QueryServiceConfigW(Service, nil, 0, Size);
    Code := GetLastError;
    if Code <> ERROR_INSUFFICIENT_BUFFER then
      Failed(Code);
    SetLength(Data, Size);
    if not QueryServiceConfigW(Service, @Data[0], Size, Size) then
      Failed(GetLastError);
    Config := PServiceConfig(@Data[0]);
    ADisplayName := PtrText(Config^.lpDisplayName);
    ABinPath := PtrText(Config^.lpBinaryPathName);
    AUsername := PtrText(Config^.lpServiceStartName);
    case Config^.dwStartType of
      2: AStartType := 'automatic';
      3: AStartType := 'manual';
      4: AStartType := 'disabled';
    else
      { drivers only (since we use EnumServicesStatusEx() with SERVICE_WIN32
        we won't get those) }
      AStartType := 'unknown';
    end;
  finally
    CloseServiceHandle(Service);
  end;
end;

procedure TWinService.QueryStatus(out AStatus: string; out APid: Int64);
var
  Service: THandle;
  Size: DWORD;
  S: TServiceStatus;
  Code: DWORD;
begin
  Service := Open(SERVICE_STATUS_QUERY);
  Code := 0;
  S := Default(TServiceStatus);
  { SC_STATUS_PROCESS_INFO }
  if not QueryServiceStatusEx(Service, 0, @S, SizeOf(S), Size) then
    Code := GetLastError;
  CloseServiceHandle(Service);
  if Code <> 0 then
    Failed(Code);
  case S.dwCurrentState of
    1: AStatus := 'stopped';
    2: AStatus := 'start_pending';
    3: AStatus := 'stop_pending';
    4: AStatus := 'running';
    5: AStatus := 'continue_pending';
    6: AStatus := 'pause_pending';
    7: AStatus := 'paused';
  else
    AStatus := 'unknown';
  end;
  APid := S.dwProcessId;
  if APid = 0 then
    APid := -1;
end;

{ The service name. This string is how a service is referenced and can be
  passed to win_service_get() to get a new WindowsService instance. }
function TWinService.Name: string;
begin
  Result := FName;
end;

{ The service display name. The value is cached when this class is
  instantiated. }
function TWinService.DisplayName: string;
begin
  Result := FDisplayName;
end;

{ The fully qualified path to the service binary/exe file as a string,
  including command line arguments. }
function TWinService.BinPath: string;
var
  A, C, D: string;
begin
  QueryConfig(A, Result, C, D);
end;

{ The name of the user that owns this service. }
function TWinService.Username: string;
var
  A, B, D: string;
begin
  QueryConfig(A, B, Result, D);
end;

function TWinService.StartType: string;
var
  A, B, C: string;
begin
  QueryConfig(A, B, C, Result);
end;

function TWinService.Pid: Int64;
var
  S: string;
begin
  QueryStatus(S, Result);
end;

function TWinService.Status: string;
var
  P: Int64;
begin
  QueryStatus(Result, P);
end;

{ Service long description. }
function TWinService.Description: string;
var
  Service: THandle;
  Size, Code: DWORD;
  Data: TByteArray;
begin
  Result := '';
  Service := Open(SERVICE_CONFIG_QUERY);
  try
    Data := nil;
    Size := 0;
    { SERVICE_CONFIG_DESCRIPTION }
    QueryServiceConfig2W(Service, 1, nil, 0, Size);
    Code := GetLastError;
    { E.g. services like 'McpManagementService' }
    if (Code = ERROR_NOT_FOUND) or (Code = ERROR_MUI_FILE_NOT_FOUND) then
      Exit;
    if Code <> ERROR_INSUFFICIENT_BUFFER then
      Failed(Code);
    SetLength(Data, Size);
    if not QueryServiceConfig2W(Service, 1, @Data[0], Size, Size) then
      Failed(GetLastError);
    Result := PtrText(PPWideChar(@Data[0])^);
  finally
    CloseServiceHandle(Service);
  end;
end;

function TWinService.ToString: string;
begin
  Result := 'WindowsService(name=' + StringX.PythonReprStr(FName) +
    ', display_name=' + StringX.PythonReprStr(FDisplayName) + ')';
end;

function WinServiceIter: TWinServiceArray;
var
  Manager: THandle;
  Data: TByteArray;
  Size, Needed, Count, Resume, Code: DWORD;
  E: PServiceEntry;
  I: Integer;
begin
  Result := nil;
  Manager := OpenSCManagerW(nil, nil, SC_MANAGER_ENUMERATE);
  if Manager = 0 then
    OsFailed(GetLastError);
  Data := nil;
  Size := 0;
  Resume := 0;
  repeat
    { SC_ENUM_PROCESS_INFO, SERVICE_WIN32, SERVICE_STATE_ALL }
    Code := 0;
    if EnumServicesStatusExW(Manager, 0, $30, 3, Pointer(Data), Size, Needed,
      Count, Resume, nil) then
      Break;
    Code := GetLastError;
    if Code <> ERROR_MORE_DATA then
      Break;
    Size := Size + Needed;
    SetLength(Data, Size);
    { from the start, with room for all }
    Resume := 0;
  until False;
  CloseServiceHandle(Manager);
  if Code <> 0 then
    OsFailed(Code);
  SetLength(Result, Count);
  E := PServiceEntry(Pointer(Data));
  for I := 0 to High(Result) do
  begin
    Result[I].FName := PtrText(E^.lpServiceName);
    Result[I].FDisplayName := PtrText(E^.lpDisplayName);
    Inc(E);
  end;
end;

function WinServiceGet(const AName: string): TWinService;
var
  B, C, D: string;
begin
  Result.FName := AName;
  Result.FDisplayName := '';
  Result.QueryConfig(Result.FDisplayName, B, C, D);
end;

initialization
  Windows.InitializeCriticalSection(LoadLock);

{$ENDIF}

end.
