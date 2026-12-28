unit PsLinux;

{ PsLinux - the part of PsUtil for Linux, from the files in /proc and /sys
  and the C library. A program uses PsUtil.

  Translated from psutil 7.2.2: _pslinux.py, _psposix.py, arch/linux/*.c and
  arch/posix/*.c (BSD-3-Clause; see NOTICE.md and LICENSE-psutil.txt).

  Adaptations:
    - ProcRoot is PROCFS_PATH. SysRoot and DevRoot are the same for /sys and
      /dev, and UtmpPath for the list of the users. A test, or a program that
      looks at the files of a container, can change them.
    - Lists are in the order of the numbers or the names, where psutil has
      the order of the directory.
    - The names of threads may contain ')', which psutil 7.2.2 takes for the
      end of the name in Process.threads.
    - The limits of a thermal zone with several trip points are divided by
      1000 once. psutil 7.2.2 does that again after each trip point.
    - A line end in a command line or in the environment stays as it is;
      Python makes one line feed of a carriage return.
    - The text of a warning about the memory is not written. The fields that
      are missing are in TPsVirtualMemory.Missing.
    - On other systems the unit is empty. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{$IFDEF LINUX}

uses
  SysUtils, Classes, PyTypes, PyErrors, PsTypes;

var
  ProcRoot: string = '/proc';
  SysRoot: string = '/sys';
  DevRoot: string = '/dev';
  { '' is the file of the system }
  UtmpPath: string = '';

type
  TLinuxProcess = class(TPsProcessPart)
  private
    FOneshot: Boolean;
    FHasCTime: Boolean;
    FCTime: Double;
    FHasStat, FHasStatus, FHasSmaps: Boolean;
    { the name, and the fields after it }
    FStat: TStringArray;
    FStatName, FStatus, FSmaps: string;
    function Dir: string;
    procedure Fail(E: EPyOSError);
    function IsZombie: Boolean;
    procedure RaiseIfZombie;
    procedure RaiseIfNotAlive;
    function ReadLinkOf(const FileName: string): string;
    function Stat: TStringArray;
    function StatusFile: string;
    function SmapsFile: string;
    function StatusIds(const Key: string): TPsIds;
    procedure SmapsRollup(out Uss, Pss, Swap: Int64);
    procedure SmapsSums(out Uss, Pss, Swap: Int64);
  public
    procedure OneshotEnter; override;
    procedure OneshotExit; override;
    function Identity: Double; override;
    function Name: string; override;
    function Exe: string; override;
    function CmdLine: TStringArray; override;
    function Environ: TPsEnviron; override;
    function Terminal: string; override;
    function Username: string; override;
    function IoCounters: TPsIo; override;
    function CpuTimes: TPsProcCpuTimes; override;
    function CpuNum: Integer; override;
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
    procedure RLimitGet(Resource: Integer; out Soft, Hard: Int64); override;
    procedure RLimitSet(Resource: Integer; Soft, Hard: Int64); override;
    function CpuAffinityGet: TIntArray; override;
    procedure CpuAffinitySet(const Cpus: TIntArray); override;
    function EligibleCpus: TIntArray; override;
    function Status: string; override;
    function OpenFiles: TPsOpenFileArray; override;
    function NetConnections(const Kind: string): TPsConnectionArray; override;
    function NumFds: Integer; override;
    function Ppid: Int64; override;
    function Uids: TPsIds; override;
    function Gids: TPsIds; override;
    procedure SendSignal(Sig: Integer); override;
    procedure Suspend; override;
    procedure Resume; override;
    procedure Terminate; override;
    procedure Kill; override;
  end;

  TLinuxPlatform = class(TPsPlatform)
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
    function NetConnections(const Kind: string): TPsConnectionArray; override;
    function NetIfAddrs: TPsNicAddrArray; override;
    function NetIfStats: TPsNicStatsArray; override;
    function SensorsTemperatures: TPsTemperatureArray; override;
    function SensorsFans: TPsFanArray; override;
    function SensorsBattery(out Battery: TPsBattery): Boolean; override;
    function BootTime: Double; override;
    function Users: TPsUserArray; override;
  end;

{ cpu_count without sysconf: from /proc/cpuinfo or /proc/stat; 0 is None }
function CpuCountFromProc: Integer;
{ MemAvailable, for a kernel older than 3.14 that does not give it }
function CalculateAvailVMem: Int64;
{ The device of a file system by its number, for one that is named
  /dev/root; '' when it is not found }
function FindRootDevice(Major, Minor: Int64): string;
{ 'r', 'w', 'a', 'r+' or 'a+' out of the flags of open }
function FileFlagsToMode(Flags: Integer): string;
{ The connections of one process, or of all with the Pid -1 }
function Retrieve(const Kind: string; APid: Int64): TPsConnectionArray;

{$ENDIF}

implementation

{$IFDEF LINUX}

uses
  BaseUnix, CTypes, Os, OsPosix, Glob, SocketX, StringX, PwdX, TimeX;

const
  CLIB = 'c';
  DISK_SECTOR_SIZE = 512;
  NR_IOPRIO_SET = {$IF defined(CPUX86_64)}251
    {$ELSEIF defined(CPUI386)}289
    {$ELSEIF defined(CPUARM)}314
    {$ELSEIF defined(CPUPOWERPC)}273
    {$ELSE}30{$ENDIF};
  NR_IOPRIO_GET = NR_IOPRIO_SET + 1;
  IOPRIO_WHO_PROCESS = 1;
  IOPRIO_CLASS_SHIFT = 13;
  SIOCGIFFLAGS = $8913;
  SIOCGIFMTU = $8921;
  SIOCETHTOOL = $8946;
  ETHTOOL_GSET = 1;
  NI_NUMERICHOST = 1;
  IFF_BROADCAST = 2;
  IFF_POINTOPOINT = $10;
  USER_PROCESS = 7;
  NIC_FLAGS: array[0..15] of string = ('up', 'broadcast', 'debug',
    'loopback', 'pointopoint', 'notrailers', 'running', 'noarp', 'promisc',
    'allmulti', 'master', 'slave', 'multicast', 'portsel', 'automedia',
    'dynamic');

type
  { struct mntent }
  TMntEnt = record
    FsName, Dir, FsType, Opts: PChar;
    Freq, PassNo: cint;
  end;
  PMntEnt = ^TMntEnt;
  { struct ifaddrs }
  PIfAddrs = ^TIfAddrs;
  TIfAddrs = record
    Next: PIfAddrs;
    Name: PChar;
    Flags: cuint;
    Addr, NetMask, Other: PByte;
    Data: Pointer;
  end;
  { struct ifreq }
  TIfReq = record
    Name: array[0..15] of Char;
    case Integer of
      0: (Flags: cshort);
      1: (Mtu: cint);
      2: (Data: Pointer);
      3: (Room: array[0..23] of Byte);
  end;
  { struct ethtool_cmd }
  TEthtoolCmd = record
    Cmd, Supported, Advertising: LongWord;
    Speed: Word;
    Duplex, Port, PhyAddress, Transceiver, AutoNeg, MdioSupport: Byte;
    MaxTxPkt, MaxRxPkt: LongWord;
    SpeedHi: Word;
    EthTpMdix, EthTpMdixCtrl: Byte;
    LpAdvertising: LongWord;
    Reserved: array[0..1] of LongWord;
  end;
  { struct utmpx }
  TUtmpX = record
    Kind: cshort;
    Pid: cint;
    Line: array[0..31] of Char;
    Id: array[0..3] of Char;
    User: array[0..31] of Char;
    Host: array[0..255] of Char;
    ExitStatus: array[0..1] of cshort;
    {$IF defined(CPU64) and not defined(CPUX86_64) and
      not defined(CPUPOWERPC64)}
    Session: Int64;
    Sec, USec: Int64;
    {$ELSE}
    Session: cint;
    Sec, USec: cint;
    {$ENDIF}
    AddrV6: array[0..3] of cint;
    Unused: array[0..19] of Char;
  end;
  PUtmpX = ^TUtmpX;
  { struct sysinfo }
  TSysInfo = record
    UpTime: clong;
    Loads: array[0..2] of culong;
    TotalRam, FreeRam, SharedRam, BufferRam, TotalSwap, FreeSwap: culong;
    Procs, Pad: cushort;
    TotalHigh, FreeHigh: culong;
    MemUnit: cuint;
    Room: array[0..63] of Byte;
  end;
  TRLimit64 = record
    Cur, Max: QWord;
  end;

function c_errno: pcint; cdecl; external CLIB name '__errno_location';
function c_syscall(Number: clong; A, B, C: clong): clong; cdecl;
  external CLIB name 'syscall';
function c_setmntent(FileName, Mode: PChar): Pointer; cdecl;
  external CLIB name 'setmntent';
function c_getmntent(F: Pointer): PMntEnt; cdecl;
  external CLIB name 'getmntent';
function c_endmntent(F: Pointer): cint; cdecl; external CLIB name 'endmntent';
function c_getifaddrs(out List: PIfAddrs): cint; cdecl;
  external CLIB name 'getifaddrs';
procedure c_freeifaddrs(List: PIfAddrs); cdecl;
  external CLIB name 'freeifaddrs';
function c_getnameinfo(Addr: PByte; AddrLen: cuint; Host: PChar;
  HostLen: cuint; Serv: PChar; ServLen: cuint; Flags: cint): cint; cdecl;
  external CLIB name 'getnameinfo';
function c_socket(Domain, Kind, Protocol: cint): cint; cdecl;
  external CLIB name 'socket';
function c_utmpxname(Name: PChar): cint; cdecl;
  external CLIB name 'utmpxname';
procedure c_setutxent; cdecl; external CLIB name 'setutxent';
function c_getutxent: PUtmpX; cdecl; external CLIB name 'getutxent';
procedure c_endutxent; cdecl; external CLIB name 'endutxent';
function c_sysinfo(out Info: TSysInfo): cint; cdecl;
  external CLIB name 'sysinfo';
function c_prlimit(Pid, Resource: cint; NewLimit, OldLimit: Pointer): cint;
  cdecl; external CLIB name 'prlimit64';

var
  { the calls of utmpx share one place in the C library }
  UtmpLock: TRTLCriticalSection;
  ClockTicks: Double = 0;
  PageSize: Int64 = 0;

{ ---- files and numbers ---- }

{ the last error of the C library. DOWNPORT: raise -> error code }
function LastError(const Origin: string): EPyOSError;
var
  Code: cint;
begin
  Code := c_errno^;
  Result := PyErrors.PyOSErrorText(Code, PyErrors.PyStrError(Code) +
    ' (originated from ' + Origin + ')');
end;

function ReadFile(const Path: string): string;
var
  Fd: cint;
  N, Used: TSsize;
  Code: Integer;
begin
  Result := '';
  repeat
    Fd := FpOpen(Path, O_RDONLY or O_CLOEXEC);
  until (Fd >= 0) or (fpgeterrno <> ESysEINTR);
  { DOWNPORT: raise -> error code }
  if Fd < 0 then
    raise PyErrors.PyOSError(fpgeterrno, StringX.PythonReprStr(Path));
  Code := 0;
  Used := 0;
  try
    repeat
      if Length(Result) - Used < 4096 then
        SetLength(Result, Length(Result) * 2 + 32768);
      N := FpRead(Fd, Result[Used + 1], Length(Result) - Used);
      if N > 0 then
        Inc(Used, N)
      else if N < 0 then
        Code := fpgeterrno;
      if (N < 0) and (Code = ESysEINTR) then
      begin
        Code := 0;
        N := 1;
      end;
    until N <= 0;
  finally
    FpClose(Fd);
  end;
  { DOWNPORT: raise -> error code }
  if Code <> 0 then
    raise PyErrors.PyOSError(Code);
  SetLength(Result, Used);
end;

{ cat() with a fallback: False when the file can't be read }
function TryReadFile(const Path: string; out Text: string): Boolean;
begin
  Result := True;
  Text := '';
  try
    Text := ReadFile(Path);
  except
    on E: EPyOSError do
      Result := False;
  end;
end;

function IsSpace(C: Char): Boolean; inline;
begin
  Result := C in [' ', #9..#13];
end;

{ bytes.strip() }
function Strip(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and IsSpace(S[A]) do
    Inc(A);
  while (B >= A) and IsSpace(S[B]) do
    Dec(B);
  Result := Copy(S, A, B - A + 1);
end;

{ S.split(None, MaxSplit) }
function Fields(const S: string; MaxSplit: Integer = MaxInt): TStringArray;
var
  P, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  P := 1;
  while True do
  begin
    while (P <= Length(S)) and IsSpace(S[P]) do
      Inc(P);
    if P > Length(S) then
      Break;
    if N = Length(Result) then
      SetLength(Result, N * 2 + 16);
    Start := P;
    if N = MaxSplit then
      P := Length(S) + 1
    else
      while (P <= Length(S)) and not IsSpace(S[P]) do
        Inc(P);
    Result[N] := Copy(S, Start, P - Start);
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ the lines, without their ends }
function Lines(const S: string): TStringArray;
var
  P, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for P := 1 to Length(S) + 1 do
    if (P > Length(S)) or (S[P] = #10) then
    begin
      if (P > Length(S)) and (Start > Length(S)) then
        Break;
      if N = Length(Result) then
        SetLength(Result, N * 2 + 16);
      Result[N] := Copy(S, Start, P - Start);
      Inc(N);
      Start := P + 1;
    end;
  SetLength(Result, N);
end;

function StartsWith(const S, Start: string): Boolean; inline;
begin
  Result := Copy(S, 1, Length(Start)) = Start;
end;

function EndsWith(const S, Tail: string): Boolean; inline;
begin
  Result := (Length(S) >= Length(Tail)) and
    (Copy(S, Length(S) - Length(Tail) + 1, Length(Tail)) = Tail);
end;

function TryInt(const S: string; out Value: Int64): Boolean;
var
  T: string;
  I, Start: Integer;
begin
  Value := 0;
  T := Strip(S);
  Start := 1;
  if (T <> '') and (T[1] in ['+', '-']) then
    Start := 2;
  if Length(T) < Start then
    Exit(False);
  for I := Start to Length(T) do
    if not (T[I] in ['0'..'9']) then
      Exit(False);
  Result := TryStrToInt64(T, Value);
  { counters of 64 bits without a sign }
  if not Result then
  begin
    Result := TryStrToQWord(T, QWord(Value));
    if Result then
      Value := High(Int64);
  end;
end;

function ToInt(const S: string): Int64;
begin
  { DOWNPORT: raise -> error code }
  if not TryInt(S, Result) then
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      StringX.PythonReprStr(S));
end;

function TryFloat(const S: string; out Value: Double): Boolean;
var
  T: string;
  I, Code: Integer;
begin
  Value := 0;
  T := Strip(S);
  if T = '' then
    Exit(False);
  for I := 1 to Length(T) do
    if not (T[I] in ['0'..'9', '+', '-', '.', 'e', 'E']) then
      Exit(False);
  Val(T, Value, Code);
  Result := Code = 0;
end;

function ToFloat(const S: string): Double;
begin
  { DOWNPORT: raise -> error code }
  if not TryFloat(S, Result) then
    raise EPyValueError.Create('could not convert string to float: ' +
      StringX.PythonReprStr(S));
end;

{ the number after Key, wherever Key stands, as re.findall does; From goes on
  behind the number }
function NumberAfter(const Data, Key: string; var From: Integer;
  out Value: Int64): Boolean;
var
  P, Start: Integer;
begin
  Value := 0;
  while True do
  begin
    P := Pos(Key, Data, From);
    if P = 0 then
      Exit(False);
    Start := P + Length(Key);
    From := Start;
    while (From <= Length(Data)) and (Data[From] in ['0'..'9']) do
      Inc(From);
    if From > Start then
      Exit(TryInt(Copy(Data, Start, From - Start), Value));
  end;
end;

function StatExists(const Path: string): Boolean;
var
  St: BaseUnix.stat;
begin
  Result := FpStat(Path, St) = 0;
end;

{ path_exists_strict: an error when it is not allowed to look }
function PathExistsStrict(const Path: string): Boolean;
var
  St: BaseUnix.stat;
begin
  Result := FpStat(Path, St) = 0;
  { DOWNPORT: raise -> error code }
  if not Result and
    ((fpgeterrno = ESysEACCES) or (fpgeterrno = ESysEPERM)) then
    raise PyErrors.PyOSError(fpgeterrno, StringX.PythonReprStr(Path));
end;

function IsFileStrict(const Path: string): Boolean;
var
  St: BaseUnix.stat;
begin
  Result := FpStat(Path, St) = 0;
  { DOWNPORT: raise -> error code }
  if not Result and
    ((fpgeterrno = ESysEACCES) or (fpgeterrno = ESysEPERM)) then
    raise PyErrors.PyOSError(fpgeterrno, StringX.PythonReprStr(Path));
  if Result then
    Result := FpS_ISREG(St.st_mode);
end;

{ os.readlink, where Linux adds a text to the name of a file that is gone }
function ReadLink(const Path: string): string;
var
  P: Integer;
begin
  Result := Os.OsReadlink(Path);
  { readlink() might return paths containing null bytes ('\x00') resulting
    in "TypeError: must be encoded string without NULL bytes, not str"
    errors when the string is passed to other fs-related functions }
  P := Pos(#0, Result);
  if P > 0 then
    SetLength(Result, P - 1);
  if EndsWith(Result, ' (deleted)') and not PathExistsStrict(Result) then
    SetLength(Result, Length(Result) - 10);
end;

{ the names that are numbers, in the order of the numbers }
function NumbersIn(const Path: string): TInt64Array;
var
  Names: TStringArray;
  I, K, N: Integer;
  V: Int64;
begin
  Names := Os.OsListdir(Path);
  Result := nil;
  SetLength(Result, Length(Names));
  N := 0;
  for I := 0 to High(Names) do
    if (Names[I] <> '') and (Names[I][1] in ['0'..'9']) and
      TryInt(Names[I], V) then
    begin
      { the kernel gives them nearly sorted }
      K := N;
      while (K > 0) and (Result[K - 1] > V) do
      begin
        Result[K] := Result[K - 1];
        Dec(K);
      end;
      Result[K] := V;
      Inc(N);
    end;
  SetLength(Result, N);
end;

procedure SortNames(var Names: TStringArray);
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    L.CaseSensitive := True;
    L.UseLocale := False;
    for I := 0 to High(Names) do
      L.Add(Names[I]);
    L.Sort;
    for I := 0 to L.Count - 1 do
      Names[I] := L[I];
  finally
    L.Free;
  end;
end;

{ sorted, and each one once }
function Unique(const Names: TStringArray): TStringArray;
var
  I, N: Integer;
begin
  Result := Copy(Names);
  SortNames(Result);
  N := 0;
  for I := 0 to High(Result) do
    if (I = 0) or (Result[I] <> Result[N - 1]) then
    begin
      Result[N] := Result[I];
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ glob.glob below SysRoot; the results have no SysRoot }
function SysGlob(const Pattern: string): TStringArray;
var
  I: Integer;
begin
  Result := Glob.Glob(Glob.GlobEscape(SysRoot) + Pattern);
  for I := 0 to High(Result) do
    Delete(Result[I], 1, Length(SysRoot));
  SortNames(Result);
end;

function BaseName(const Path: string): string;
begin
  Result := Copy(Path, LastDelimiter('/', Path) + 1, MaxInt);
end;

function DirName(const Path: string): string;
begin
  Result := Copy(Path, 1, LastDelimiter('/', Path) - 1);
end;

{ ---- memory ---- }

type
  TMemInfo = record
    Names: TStringArray;
    Values: TInt64Array;
  end;

function ReadMemInfo: TMemInfo;
var
  L, F: TStringArray;
  I: Integer;
begin
  L := Lines(ReadFile(ProcRoot + '/meminfo'));
  Result.Names := nil;
  Result.Values := nil;
  SetLength(Result.Names, Length(L));
  SetLength(Result.Values, Length(L));
  for I := 0 to High(L) do
  begin
    F := Fields(L[I]);
    { DOWNPORT: raise -> error code }
    if Length(F) < 2 then
      raise EPyIndexError.Create('list index out of range');
    Result.Names[I] := F[0];
    Result.Values[I] := ToInt(F[1]) * 1024;
  end;
end;

function MemGet(const M: TMemInfo; const Name: string;
  out Value: Int64): Boolean;
var
  I: Integer;
begin
  Value := 0;
  for I := High(M.Names) downto 0 do
    if M.Names[I] = Name then
    begin
      Value := M.Values[I];
      Exit(True);
    end;
  Result := False;
end;

function MemNeed(const M: TMemInfo; const Name: string): Int64;
begin
  { DOWNPORT: raise -> error code }
  if not MemGet(M, Name, Result) then
    raise EPyKeyError.Create('b' + StringX.PythonReprStr(Name));
end;

{ Fallback for kernels < 3.14 where /proc/meminfo does not provide
  "MemAvailable", see:
  https://blog.famzah.net/2014/09/24/
  This code reimplements the algorithm outlined here:
  https://git.kernel.org/cgit/linux/kernel/git/torvalds/linux.git/commit/
      ?id=34e431b0ae398fc54ea69ff85ec700722c9da773 }
function AvailOf(const M: TMemInfo): Int64;
var
  Free_, Cached, ActiveFile, InactiveFile, Reclaimable: Int64;
  Low, Avail, PageCache, Half: Double;
  Text, S: string;
  F: TStringArray;
begin
  Free_ := MemNeed(M, 'MemFree:');
  MemGet(M, 'Cached:', Cached);
  { kernel 2.6.13 or older }
  if not MemGet(M, 'Active(file):', ActiveFile) or
    not MemGet(M, 'Inactive(file):', InactiveFile) or
    not MemGet(M, 'SReclaimable:', Reclaimable) or
    not TryReadFile(ProcRoot + '/zoneinfo', Text) then
    Exit(Free_ + Cached);
  Low := 0;
  for S in Lines(Text) do
  begin
    F := Fields(S);
    if (Length(F) > 1) and StartsWith(F[0], 'low') then
      Low := Low + ToInt(F[1]);
  end;
  Low := Low * PageSize;
  Avail := Free_ - Low;
  PageCache := Double(ActiveFile + 0.0) + InactiveFile;
  Half := PageCache / 2;
  if Low < Half then
    Half := Low;
  Avail := Avail + (PageCache - Half);
  Half := Reclaimable / 2.0;
  if Low < Half then
    Half := Low;
  Avail := Avail + (Reclaimable - Half);
  Result := Trunc(Avail);
end;

function CalculateAvailVMem: Int64;
begin
  Result := AvailOf(ReadMemInfo);
end;

function TLinuxPlatform.VirtualMemory: TPsVirtualMemory;
var
  M: TMemInfo;
  A, B, C: Int64;

  procedure Missing(const Name: string);
  begin
    SetLength(Result.Missing, Length(Result.Missing) + 1);
    Result.Missing[High(Result.Missing)] := Name;
  end;

begin
  Result := Default(TPsVirtualMemory);
  M := ReadMemInfo;
  { /proc doc states that the available fields in /proc/meminfo vary by
    architecture and compile options, but these 3 values are also returned
    by sysinfo(2); as such we assume they are always there. }
  Result.Total := MemNeed(M, 'MemTotal:');
  Result.Free := MemNeed(M, 'MemFree:');
  if not MemGet(M, 'Buffers:', Result.Buffers) then
    Missing('buffers');
  if not MemGet(M, 'Cached:', Result.Cached) then
    Missing('cached')
  else
  begin
    { "free" cmdline utility sums reclaimable to cached. }
    MemGet(M, 'SReclaimable:', A);
    Inc(Result.Cached, A);
  end;
  if not MemGet(M, 'Shmem:', Result.Shared) and
    not MemGet(M, 'MemShared:', Result.Shared) then
    Missing('shared');
  if not MemGet(M, 'Active:', Result.Active) then
    Missing('active');
  if not MemGet(M, 'Inactive:', Result.Inactive) then
    if MemGet(M, 'Inact_dirty:', A) and MemGet(M, 'Inact_clean:', B) and
      MemGet(M, 'Inact_laundry:', C) then
      Result.Inactive := A + B + C
    else
      Missing('inactive');
  MemGet(M, 'Slab:', Result.Slab);

  { - starting from 4.4.0 we match free's "available" column.
    - it might be 0 in an LXC container }
  if not MemGet(M, 'MemAvailable:', Result.Available) or
    (Result.Available = 0) then
    Result.Available := AvailOf(M);
  if Result.Available < 0 then
  begin
    Result.Available := 0;
    Missing('available');
  end
  else if Result.Available > Result.Total then
    { If avail is greater than total or our calculation overflows, that's
      symptomatic of running within a LXC container }
    Result.Available := Result.Free;
  Result.Used := Result.Total - Result.Available;
  Result.Percent := PsTypes.UsagePercent(Result.Used, Result.Total);
end;

function TLinuxPlatform.SwapMemory: TPsSwapMemory;
var
  M: TMemInfo;
  Info: TSysInfo;
  S, Text: string;
  HasIn, HasOut: Boolean;
begin
  Result := Default(TPsSwapMemory);
  M := ReadMemInfo;
  if not MemGet(M, 'SwapTotal:', Result.Total) or
    not MemGet(M, 'SwapFree:', Result.Free) then
  begin
    { see https://github.com/giampaolo/psutil/issues/722
      DOWNPORT: raise -> error code }
    if c_sysinfo(Info) <> 0 then
      raise LastError('sysinfo');
    Result.Total := Int64(Info.TotalSwap) * Info.MemUnit;
    Result.Free := Int64(Info.FreeSwap) * Info.MemUnit;
  end;
  Result.Used := Result.Total - Result.Free;
  Result.Percent := PsTypes.UsagePercent(Result.Used, Result.Total);
  { get pgin/pgouts }
  if not TryReadFile(ProcRoot + '/vmstat', Text) then
    Exit;
  HasIn := False;
  HasOut := False;
  for S in Lines(Text) do
  begin
    { values are expressed in 4 kilo bytes, we want bytes instead }
    if StartsWith(S, 'pswpin') then
    begin
      Result.Sin := ToInt(Fields(S)[1]) * 4 * 1024;
      HasIn := True;
    end
    else if StartsWith(S, 'pswpout') then
    begin
      Result.Sout := ToInt(Fields(S)[1]) * 4 * 1024;
      HasOut := True;
    end;
    if HasIn and HasOut then
      Exit;
  end;
  { we might get here when dealing with exotic Linux flavors, see:
    https://github.com/giampaolo/psutil/issues/313 }
  Result.Sin := 0;
  Result.Sout := 0;
end;

{ ---- the processor ---- }

function CpuLine(const Line: string): TPsCpuTimes;
var
  F: TStringArray;

  function At(I: Integer): Double;
  begin
    Result := 0;
    if I <= High(F) then
      Result := ToFloat(F[I]) / ClockTicks;
  end;

begin
  F := Fields(Line);
  Result := Default(TPsCpuTimes);
  Result.User := At(1);
  Result.Nice := At(2);
  Result.System := At(3);
  Result.Idle := At(4);
  Result.Iowait := At(5);
  Result.Irq := At(6);
  Result.Softirq := At(7);
  { Linux >= 2.6.11 }
  Result.Steal := At(8);
  { Linux >= 2.6.24 }
  Result.Guest := At(9);
  { Linux >= 3.2.0 }
  Result.GuestNice := At(10);
end;

function TLinuxPlatform.CpuTimes: TPsCpuTimes;
var
  L: TStringArray;
begin
  L := Lines(ReadFile(ProcRoot + '/stat'));
  { DOWNPORT: raise -> error code }
  if L = nil then
    raise EPyValueError.Create(ProcRoot + '/stat is empty');
  Result := CpuLine(L[0]);
end;

function TLinuxPlatform.PerCpuTimes: TPsCpuTimesArray;
var
  L: TStringArray;
  I: Integer;
begin
  Result := nil;
  L := Lines(ReadFile(ProcRoot + '/stat'));
  { get rid of the first line which refers to system wide CPU stats }
  for I := 1 to High(L) do
    if StartsWith(L[I], 'cpu') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := CpuLine(L[I]);
    end;
end;

function CpuCountFromProc: Integer;
var
  S: string;
begin
  Result := 0;
  { as a second fallback we try to parse /proc/cpuinfo }
  for S in Lines(ReadFile(ProcRoot + '/cpuinfo')) do
    if StartsWith(LowerCase(S), 'processor') then
      Inc(Result);
  { unknown format (e.g. amrel/sparc architectures), see:
    https://github.com/giampaolo/psutil/issues/200
    try to parse /proc/stat as a last resort }
  if Result = 0 then
    for S in Lines(ReadFile(ProcRoot + '/stat')) do
      if StartsWith(S, 'cpu') and (Length(S) > 3) and
        (S[4] in ['0'..'9']) then
        Inc(Result);
end;

function TLinuxPlatform.CpuCountLogical: Integer;
begin
  Result := OsPosix.Sysconf('SC_NPROCESSORS_ONLN');
  if Result < 1 then
    Result := CpuCountFromProc;
end;

function TLinuxPlatform.CpuCountCores: Integer;
var
  Paths, Found: TStringArray;
  S, Key: string;
  I, N, P: Integer;
  Ids, Cores: TInt64Array;
  Value, Id, Count: Int64;
  HasId, HasCount: Boolean;
begin
  { Method #1
    These 2 files are the same but */core_cpus_list is newer while
    */thread_siblings_list is deprecated and may disappear in the future. }
  Paths := SysGlob('/devices/system/cpu/cpu[0-9]*/topology/core_cpus_list');
  if Paths = nil then
    Paths := SysGlob(
      '/devices/system/cpu/cpu[0-9]*/topology/thread_siblings_list');
  Found := nil;
  SetLength(Found, Length(Paths));
  for I := 0 to High(Paths) do
    Found[I] := Strip(ReadFile(SysRoot + Paths[I]));
  Result := Length(Unique(Found));
  if Result <> 0 then
    Exit;

  { Method #2 }
  Ids := nil;
  Cores := nil;
  HasId := False;
  HasCount := False;
  Id := 0;
  Count := 0;
  for S in Lines(ReadFile(ProcRoot + '/cpuinfo')) do
  begin
    Key := LowerCase(Strip(S));
    if Key = '' then
    begin
      { new section }
      if HasId and HasCount then
      begin
        N := 0;
        while (N < Length(Ids)) and (Ids[N] <> Id) do
          Inc(N);
        if N = Length(Ids) then
        begin
          SetLength(Ids, N + 1);
          SetLength(Cores, N + 1);
          Ids[N] := Id;
        end;
        Cores[N] := Count;
      end;
      HasId := False;
      HasCount := False;
    end
    else if StartsWith(Key, 'physical id') or StartsWith(Key, 'cpu cores') then
    begin
      { ongoing section }
      P := Pos(#9':', Key);
      { DOWNPORT: raise -> error code }
      if P = 0 then
        raise EPyValueError.Create('not enough values to unpack ' +
          '(expected 2, got 1)');
      Value := ToInt(Copy(Key, P + 2, MaxInt));
      Key := Copy(Key, 1, P - 1);
      if Key = 'physical id' then
      begin
        Id := Value;
        HasId := True;
      end
      else if Key = 'cpu cores' then
      begin
        Count := Value;
        HasCount := True;
      end;
    end;
  end;
  { DOWNPORT: 0 stands for None }
  for I := 0 to High(Cores) do
    Inc(Result, Cores[I]);
end;

function TLinuxPlatform.CpuStats: TPsCpuStats;
var
  S: string;
begin
  Result := Default(TPsCpuStats);
  for S in Lines(ReadFile(ProcRoot + '/stat')) do
    if StartsWith(S, 'ctxt') then
      Result.CtxSwitches := ToInt(Fields(S, 2)[1])
    else if StartsWith(S, 'intr') then
      Result.Interrupts := ToInt(Fields(S, 2)[1])
    else if StartsWith(S, 'softirq') then
      Result.SoftInterrupts := ToInt(Fields(S, 2)[1]);
end;

function CpuInfoFreq: TDoubleArray;
var
  S: string;
begin
  Result := nil;
  for S in Lines(ReadFile(ProcRoot + '/cpuinfo')) do
    if StartsWith(LowerCase(S), 'cpu mhz') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := ToFloat(Copy(S, Pos(':', S) + 1, MaxInt));
    end;
end;

{ Contrarily to other OSes, Linux updates these values in real-time. }
function TLinuxPlatform.CpuFreq: TPsCpuFreqArray;
var
  Info: TDoubleArray;
  Paths: TStringArray;
  Numbers: TIntArray;
  I, K, P, Number: Integer;
  Text, Path: string;
  Cur: Double;
  HasCur: Boolean;
begin
  Info := CpuInfoFreq;
  Result := nil;
  if not StatExists(SysRoot + '/devices/system/cpu/cpufreq/policy0') and
    not StatExists(SysRoot + '/devices/system/cpu/cpu0/cpufreq') then
  begin
    { Alternate implementation using /proc/cpuinfo. min and max frequencies
      are not available }
    SetLength(Result, Length(Info));
    for I := 0 to High(Info) do
    begin
      Result[I] := Default(TPsCpuFreq);
      Result[I].Current := Info[I];
    end;
    Exit;
  end;
  Paths := SysGlob('/devices/system/cpu/cpufreq/policy[0-9]*');
  if Paths = nil then
    Paths := SysGlob('/devices/system/cpu/cpu[0-9]*/cpufreq');
  { by the first number in the path }
  Numbers := nil;
  SetLength(Numbers, Length(Paths));
  for I := 0 to High(Paths) do
  begin
    Path := Paths[I];
    P := 1;
    while not (Path[P] in ['0'..'9']) do
      Inc(P);
    Number := 0;
    while (P <= Length(Path)) and (Path[P] in ['0'..'9']) do
    begin
      Number := Number * 10 + Ord(Path[P]) - Ord('0');
      Inc(P);
    end;
    K := I;
    while (K > 0) and (Numbers[K - 1] > Number) do
    begin
      Numbers[K] := Numbers[K - 1];
      Paths[K] := Paths[K - 1];
      Dec(K);
    end;
    Numbers[K] := Number;
    Paths[K] := Path;
  end;
  SetLength(Result, Length(Paths));
  for I := 0 to High(Paths) do
  begin
    Result[I] := Default(TPsCpuFreq);
    Path := SysRoot + Paths[I];
    if Length(Paths) = Length(Info) then
    begin
      { take cached value from cpuinfo if available, see:
        https://github.com/giampaolo/psutil/issues/1851 }
      Cur := Info[I] * 1000;
      HasCur := True;
    end
    else
    begin
      HasCur := TryReadFile(Path + '/scaling_cur_freq', Text);
      { Likely an old RedHat, see:
        https://github.com/giampaolo/psutil/issues/1071 }
      if not HasCur then
        HasCur := TryReadFile(Path + '/cpuinfo_cur_freq', Text);
      Cur := 0;
      if HasCur then
        Cur := ToInt(Text);
    end;
    if not HasCur then
    begin
      { if cpu core is offline, set to all zeroes }
      if TryReadFile(SysRoot + '/devices/system/cpu/cpu' + IntToStr(I) +
        '/online', Text) and (Text = '0'#10) then
        Continue;
      { DOWNPORT: raise -> error code }
      raise EPyNotImplementedError.Create(
        'can''t find current frequency file');
    end;
    Result[I].Current := Trunc(Cur) / 1000;
    Result[I].Max := ToInt(ReadFile(Path + '/scaling_max_freq')) / 1000;
    Result[I].Min := ToInt(ReadFile(Path + '/scaling_min_freq')) / 1000;
  end;
end;

procedure TLinuxPlatform.GetLoadAvg(out Load1, Load5, Load15: Double);
begin
  Os.OsGetloadavg(Load1, Load5, Load15);
end;

{ ---- the network ---- }

type
  { which process has which socket }
  TInodeOwner = record
    Pid: Int64;
    Fd: Integer;
    { of the same socket and process; -1 at the end }
    Next: Integer;
  end;

  TInodes = class
  private
    { the numbers of the sockets, sorted; Objects is the first owner }
    FNames: TStringList;
    FOwners: array of TInodeOwner;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddProcess(APid: Int64);
    procedure AddAll;
    function Find(const Inode: string): Integer;
  end;

constructor TInodes.Create;
begin
  inherited Create;
  FNames := TStringList.Create;
  FNames.CaseSensitive := True;
  FNames.UseLocale := False;
  FNames.Sorted := True;
end;

destructor TInodes.Destroy;
begin
  FNames.Free;
  inherited Destroy;
end;

function TInodes.Find(const Inode: string): Integer;
begin
  if FNames.Find(Inode, Result) then
    Result := PtrInt(FNames.Objects[Result])
  else
    Result := -1;
end;

procedure TInodes.AddProcess(APid: Int64);
var
  Fds: TInt64Array;
  Dir, Name, Inode: string;
  I, K, At: Integer;
begin
  Dir := ProcRoot + '/' + IntToStr(APid) + '/fd';
  Fds := NumbersIn(Dir);
  for I := 0 to High(Fds) do
  begin
    Name := Dir + '/' + IntToStr(Fds[I]);
    try
      Inode := ReadLink(Name);
    except
      { ENOENT == file which is gone in the meantime }
      on E: EPyFileNotFoundError do
        Continue;
      on E: EPyProcessLookupError do
        Continue;
      on E: EPyOSError do
      begin
        { not a link, or a name that is too long }
        if (E.Errno = ESysEINVAL) or (E.Errno = ESysENAMETOOLONG) then
          Continue;
        raise;
      end;
    end;
    if not StartsWith(Inode, 'socket:[') then
      Continue;
    { the process is using a socket }
    Inode := Copy(Inode, 9, Length(Inode) - 9);
    if FCount = Length(FOwners) then
      SetLength(FOwners, FCount * 2 + 64);
    FOwners[FCount].Pid := APid;
    FOwners[FCount].Fd := Fds[I];
    FOwners[FCount].Next := -1;
    if not FNames.Find(Inode, At) then
      FNames.AddObject(Inode, TObject(PtrInt(FCount)))
    else
    begin
      K := PtrInt(FNames.Objects[At]);
      if FOwners[K].Pid <> APid then
        { dict.update: the later process takes the socket over }
        FNames.Objects[At] := TObject(PtrInt(FCount))
      else
      begin
        while FOwners[K].Next >= 0 do
          K := FOwners[K].Next;
        FOwners[K].Next := FCount;
      end;
    end;
    Inc(FCount);
  end;
end;

procedure TInodes.AddAll;
var
  APid: Int64;
begin
  for APid in NumbersIn(ProcRoot) do
    try
      AddProcess(APid);
    except
      { os.listdir() is gonna raise a lot of access denied exceptions in case
        of unprivileged user; that's fine as we'll just end up returning a
        connection with PID and fd set to None anyway. }
      on E: EPyFileNotFoundError do ;
      on E: EPyProcessLookupError do ;
      on E: EPyPermissionError do ;
    end;
end;

{ Accept an "ip:port" address as displayed in /proc/net/* and convert it into
  a human readable form, like:

  "0500000A:0016" -> ("10.0.0.5", 22)
  "0000000000000000FFFF00000100007F:9E49" -> ("::ffff:127.0.0.1", 40521)

  The IP address portion is a little or big endian four-byte hexadecimal
  number; that is, the least significant byte is listed first, so we need to
  reverse the order of the bytes to convert it to an IP address. The port is
  represented as a two-byte hexadecimal number. }
function DecodeAddress(const Addr: string; Family: Integer): TPsAddr;
var
  P, I, Group: Integer;
  Bytes: TByteArray;
begin
  Result := Default(TPsAddr);
  P := Pos(':', Addr);
  { DOWNPORT: raise -> error code }
  if P = 0 then
    raise EPyValueError.Create('not enough values to unpack ' +
      '(expected 2, got 1)');
  Result.Port := StrToInt('$' + Copy(Addr, P + 1, MaxInt));
  { this usually refers to a local socket in listen mode with no end-points
    connected }
  if Result.Port = 0 then
    Exit;
  Bytes := nil;
  SetLength(Bytes, (P - 1) div 2);
  for I := 0 to High(Bytes) do
  begin
    { groups of 4 bytes }
    Group := I div 4 * 4;
    {$IFDEF ENDIAN_LITTLE}
    Bytes[Group + 3 - I mod 4] :=
    {$ELSE}
    Bytes[Group + I mod 4] :=
    {$ENDIF}
      StrToInt('$' + Copy(Addr, I * 2 + 1, 2));
  end;
  Result.Ip := SocketX.InetNtop(Family, Bytes);
end;

function TcpStatus(const Code: string): string;
begin
  case Code of
    '01': Result := CONN_ESTABLISHED;
    '02': Result := CONN_SYN_SENT;
    '03': Result := CONN_SYN_RECV;
    '04': Result := CONN_FIN_WAIT1;
    '05': Result := CONN_FIN_WAIT2;
    '06': Result := CONN_TIME_WAIT;
    '07': Result := CONN_CLOSE;
    '08': Result := CONN_CLOSE_WAIT;
    '09': Result := CONN_LAST_ACK;
    '0A': Result := CONN_LISTEN;
    '0B': Result := CONN_CLOSING;
  else
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create(StringX.PythonReprStr(Code));
  end;
end;

type
  TConnCollector = class
  private
    { each connection once }
    FSeen: TStringList;
    FList: TPsConnectionArray;
    FCount: Integer;
    FInodes: TInodes;
    FFilter: Int64;
    procedure Add(const C: TPsConnection);
    procedure Inet(const FileName: string; Family, Kind: Integer);
    procedure UnixSockets(const FileName: string);
  end;

procedure TConnCollector.Add(const C: TPsConnection);
var
  Key: string;
  At: Integer;
begin
  Key := IntToStr(C.Fd) + ' ' + IntToStr(C.Family) + ' ' + IntToStr(C.Kind) +
    ' ' + IntToStr(C.Pid) + ' ' + IntToStr(C.LAddr.Port) + ' ' +
    IntToStr(C.RAddr.Port) + ' ' + C.Status + ' ' + C.RAddr.Ip + ' ' +
    C.LAddr.Ip;
  if FSeen.Find(Key, At) then
    Exit;
  FSeen.Add(Key);
  if FCount = Length(FList) then
    SetLength(FList, FCount * 2 + 16);
  FList[FCount] := C;
  Inc(FCount);
end;

{ Parse /proc/net/tcp* and /proc/net/udp* files. }
procedure TConnCollector.Inet(const FileName: string; Family, Kind: Integer);
var
  L, F: TStringArray;
  I, Owner: Integer;
  C: TPsConnection;
begin
  { IPv6 not supported }
  if EndsWith(FileName, '6') and not StatExists(FileName) then
    Exit;
  L := Lines(ReadFile(FileName));
  { skip the first line }
  for I := 1 to High(L) do
  begin
    F := Fields(L[I]);
    { DOWNPORT: raise -> error code }
    if Length(F) < 10 then
      raise EPyRuntimeError.Create('error while parsing ' + FileName +
        '; malformed line ' + IntToStr(I) + ' ' +
        StringX.PythonReprStr(L[I] + #10));
    C := Default(TPsConnection);
    C.Fd := -1;
    C.Pid := -1;
    { We assume inet sockets are unique, so we error out if there are
      multiple references to the same inode. We won't do this for UNIX
      sockets. }
    Owner := FInodes.Find(F[9]);
    if Owner >= 0 then
    begin
      C.Pid := FInodes.FOwners[Owner].Pid;
      C.Fd := FInodes.FOwners[Owner].Fd;
    end;
    if (FFilter >= 0) and (FFilter <> C.Pid) then
      Continue;
    C.Family := Family;
    C.Kind := Kind;
    C.Status := CONN_NONE;
    if Kind = SOCK_STREAM then
      C.Status := TcpStatus(F[3]);
    C.LAddr := DecodeAddress(F[1], Family);
    C.RAddr := DecodeAddress(F[2], Family);
    Add(C);
  end;
end;

{ Parse /proc/net/unix files. }
procedure TConnCollector.UnixSockets(const FileName: string);
var
  L, F: TStringArray;
  I, Owner: Integer;
  C: TPsConnection;
begin
  L := Lines(ReadFile(FileName));
  for I := 1 to High(L) do
  begin
    F := Fields(L[I]);
    if Length(F) < 7 then
    begin
      { see: https://github.com/giampaolo/psutil/issues/766 }
      if Pos(' ', L[I]) = 0 then
        Continue;
      { DOWNPORT: raise -> error code }
      raise EPyRuntimeError.Create('error while parsing ' + FileName +
        '; malformed line ' + StringX.PythonReprStr(L[I] + #10));
    end;
    C := Default(TPsConnection);
    C.Family := AF_UNIX;
    C.Status := CONN_NONE;
    { With UNIX sockets we can have a single inode referencing many file
      descriptors. }
    Owner := FInodes.Find(F[6]);
    repeat
      C.Fd := -1;
      C.Pid := -1;
      if Owner >= 0 then
      begin
        C.Pid := FInodes.FOwners[Owner].Pid;
        C.Fd := FInodes.FOwners[Owner].Fd;
        Owner := FInodes.FOwners[Owner].Next;
      end;
      if (FFilter >= 0) and (FFilter <> C.Pid) then
        Continue;
      if Length(F) = 8 then
        C.LAddr.Ip := F[7];
      C.Kind := ToInt(F[4]);
      Add(C);
    until Owner < 0;
  end;
end;

function Retrieve(const Kind: string; APid: Int64): TPsConnectionArray;
var
  Has4, Has6, HasUnix, Stream, Dgram: Boolean;
  Work: TConnCollector;
  Net: string;
begin
  Result := nil;
  Net := ProcRoot + '/net/';
  PsTypes.ConnKind(Kind, Has4, Has6, HasUnix, Stream, Dgram);
  if Kind = 'unix' then
    Stream := False;
  Work := TConnCollector.Create;
  try
    Work.FInodes := TInodes.Create;
    Work.FSeen := TStringList.Create;
    Work.FSeen.CaseSensitive := True;
    Work.FSeen.UseLocale := False;
    Work.FSeen.Sorted := True;
    Work.FFilter := APid;
    if APid >= 0 then
    begin
      Work.FInodes.AddProcess(APid);
      { no connections for this process }
      if Work.FInodes.FCount = 0 then
        Exit;
    end
    else
      Work.FInodes.AddAll;
    if Stream and Has4 then
      Work.Inet(Net + 'tcp', AF_INET, SOCK_STREAM);
    if Stream and Has6 then
      Work.Inet(Net + 'tcp6', AF_INET6, SOCK_STREAM);
    if Dgram and Has4 then
      Work.Inet(Net + 'udp', AF_INET, SOCK_DGRAM);
    if Dgram and Has6 then
      Work.Inet(Net + 'udp6', AF_INET6, SOCK_DGRAM);
    if HasUnix then
      Work.UnixSockets(Net + 'unix');
    Result := Work.FList;
    SetLength(Result, Work.FCount);
  finally
    Work.FInodes.Free;
    Work.FSeen.Free;
    Work.Free;
  end;
end;

function TLinuxPlatform.NetConnections(
  const Kind: string): TPsConnectionArray;
begin
  Result := Retrieve(Kind, -1);
end;

function TLinuxPlatform.NetIoCounters: TPsCountersArray;
const
  { bytes_sent, bytes_recv, packets_sent, packets_recv, errin, errout,
    dropin, dropout }
  Order: array[0..7] of Integer = (8, 0, 9, 1, 2, 10, 3, 11);
var
  L, F: TStringArray;
  I, K, P: Integer;
begin
  Result := nil;
  L := Lines(ReadFile(ProcRoot + '/net/dev'));
  if Length(L) < 3 then
    Exit;
  SetLength(Result, Length(L) - 2);
  for I := 2 to High(L) do
  begin
    P := LastDelimiter(':', L[I]);
    F := Fields(Copy(L[I], P + 1, MaxInt));
    { DOWNPORT: raise -> error code }
    if (P = 0) or (Length(F) <> 16) then
      raise EPyValueError.Create('can''t parse ' +
        StringX.PythonReprStr(L[I]));
    Result[I - 2].Name := Strip(Copy(L[I], 1, P - 1));
    SetLength(Result[I - 2].Values, 8);
    for K := 0 to 7 do
      Result[I - 2].Values[K] := ToInt(F[Order[K]]);
  end;
end;

{ the text of an address; '' is None }
function ConvertIpAddr(Addr: PByte; Family: Integer): string;
var
  Buf: array[0..1024] of Char;
  Len, I: Integer;
begin
  Result := '';
  if Addr = nil then
    Exit;
  if (Family = AF_INET) or (Family = AF_INET6) then
  begin
    Len := 16;
    if Family = AF_INET6 then
      Len := 28;
    Buf[0] := #0;
    if c_getnameinfo(Addr, Len, @Buf[0], SizeOf(Buf), nil, 0,
      NI_NUMERICHOST) = 0 then
      Result := StrPas(@Buf[0]);
  end
  else if Family = AF_LINK then
    { struct sockaddr_ll: sll_halen and sll_addr }
    for I := 0 to Integer(Addr[11]) - 1 do
    begin
      if I > 0 then
        Result := Result + ':';
      Result := Result + LowerCase(HexStr(Addr[12 + I], 2));
    end;
end;

function TLinuxPlatform.NetIfAddrs: TPsNicAddrArray;
var
  List, Item: PIfAddrs;
  A: TPsNicAddr;
begin
  Result := nil;
  { DOWNPORT: raise -> error code }
  if c_getifaddrs(List) <> 0 then
    raise PyErrors.PyOSError(c_errno^);
  try
    Item := List;
    while Item <> nil do
    begin
      if Item^.Addr <> nil then
      begin
        A := Default(TPsNicAddr);
        A.Name := StrPas(Item^.Name);
        A.Family := PWord(Item^.Addr)^;
        A.Address := ConvertIpAddr(Item^.Addr, A.Family);
        { If the primary address can't be determined just skip it. }
        if A.Address <> '' then
        begin
          A.Netmask := ConvertIpAddr(Item^.NetMask, A.Family);
          if Item^.Flags and IFF_BROADCAST <> 0 then
            A.Broadcast := ConvertIpAddr(Item^.Other, A.Family)
          else if Item^.Flags and IFF_POINTOPOINT <> 0 then
            A.Ptp := ConvertIpAddr(Item^.Other, A.Family);
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := A;
        end;
      end;
      Item := Item^.Next;
    end;
  finally
    c_freeifaddrs(List);
  end;
end;

{ False when the card is gone }
function NicStats(Sock: cint; const Name: string;
  out Stats: TPsNicStats): Boolean;
var
  Req: TIfReq;
  Cmd: TEthtoolCmd;
  Code, I, Flags: Integer;
  Speed: LongWord;

  function Ask(Request: TIOCtlRequest; const Origin: string): Integer;
  begin
    Result := 0;
    if FpIOCtl(Sock, Request, @Req) < 0 then
      Result := fpgeterrno;
  end;

begin
  Stats := Default(TPsNicStats);
  Stats.Name := Name;
  Req := Default(TIfReq);
  StrPLCopy(@Req.Name[0], Name, 15);
  Code := Ask(SIOCGIFMTU, 'ioctl(SIOCGIFMTU)');
  if Code = 0 then
  begin
    Stats.Mtu := Req.Mtu;
    Code := Ask(SIOCGIFFLAGS, 'ioctl(SIOCGIFFLAGS)');
  end;
  if Code = 0 then
  begin
    Flags := Word(Req.Flags);
    for I := 0 to High(NIC_FLAGS) do
      if Flags and (1 shl I) <> 0 then
      begin
        if Stats.Flags <> '' then
          Stats.Flags := Stats.Flags + ',';
        Stats.Flags := Stats.Flags + NIC_FLAGS[I];
      end;
    Stats.IsUp := Flags and $40 <> 0;
    Cmd := Default(TEthtoolCmd);
    Cmd.Cmd := ETHTOOL_GSET;
    Req.Data := @Cmd;
    Code := Ask(SIOCETHTOOL, 'ioctl(SIOCETHTOOL)');
    if Code = 0 then
    begin
      case Cmd.Duplex of
        0: Stats.Duplex := NIC_DUPLEX_HALF;
        1: Stats.Duplex := NIC_DUPLEX_FULL;
      else
        Stats.Duplex := NIC_DUPLEX_UNKNOWN;
      end;
      Speed := LongWord(Cmd.SpeedHi) shl 16 or Cmd.Speed;
      { SPEED_UNKNOWN is -1 }
      if Speed <= High(Integer) then
        Stats.Speed := Speed;
    end
    else if (Code = ESysEOPNOTSUPP) or (Code = ESysEINVAL) then
      { EOPNOTSUPP may occur in case of wi-fi cards. For EINVAL see:
        https://github.com/giampaolo/psutil/issues/797 }
      Code := 0;
  end;
  { DOWNPORT: raise -> error code }
  if (Code <> 0) and (Code <> ESysENODEV) then
    raise PyErrors.PyOSError(Code, StringX.PythonReprStr(Name));
  { https://github.com/giampaolo/psutil/issues/1279 }
  Result := Code = 0;
end;

function TLinuxPlatform.NetIfStats: TPsNicStatsArray;
var
  Nics: TPsCountersArray;
  I, N: Integer;
  Sock: cint;
begin
  Nics := NetIoCounters;
  Result := nil;
  SetLength(Result, Length(Nics));
  Sock := c_socket(AF_INET, SOCK_DGRAM, 0);
  { DOWNPORT: raise -> error code }
  if Sock < 0 then
    raise LastError('socket()');
  N := 0;
  try
    for I := 0 to High(Nics) do
      if NicStats(Sock, Nics[I].Name, Result[N]) then
        Inc(N);
  finally
    FpClose(Sock);
  end;
  SetLength(Result, N);
end;

{ ---- disks ---- }

function TLinuxPlatform.DiskUsage(const Path: string): TPsDiskUsage;
var
  St: OsPosix.TStatVfsResult;
begin
  St := OsPosix.StatVfs(Path);
  { Total space which is only available to root (unless changed at system
    level). }
  Result.Total := St.f_blocks * St.f_frsize;
  { Total used space on disk, from the space that is free for root }
  Result.Used := Result.Total - Int64(St.f_bfree * St.f_frsize);
  { Remaining free space usable by user. }
  Result.Free := St.f_bavail * St.f_frsize;
  { User usage percent compared to the total amount of space the user can use.
    This number would be higher if compared to root's because the user has
    less space (usually -5%). }
  Result.Percent := PsTypes.UsagePercent(Result.Used,
    Result.Used + Result.Free);
end;

{ /sys/block is the real disks, and the virtual ones too }
function IsStorageDevice(const Name: string): Boolean;
begin
  { Re-adapted from iostat source code, see:
    https://github.com/sysstat/sysstat/blob/
        97912938cd476645b267280069e83b1c8dc0e1c7/common.c#L208
    Some devices may have a slash in their name (e.g. cciss/c0d0...). }
  Result := StatExists(SysRoot + '/block/' +
    StringReplace(Name, '/', '!', [rfReplaceAll]));
end;

function TLinuxPlatform.DiskIoCounters(PerDisk: Boolean): TPsCountersArray;
var
  Count: Integer = 0;

  procedure Add(const Name: string; const V: array of Int64);
  var
    I, K: Integer;
  begin
    if not PerDisk and not IsStorageDevice(Name) then
      { perdisk=False means we want to calculate totals so we skip partitions
        (e.g. 'sda1', 'nvme0n1p1') and only include base disk devices (e.g.
        'sda', 'nvme0n1'). }
      Exit;
    I := 0;
    while (I < Count) and (Result[I].Name <> Name) do
      Inc(I);
    if I = Count then
    begin
      Inc(Count);
      SetLength(Result, Count);
      Result[I].Name := Name;
    end;
    SetLength(Result[I].Values, 9);
    for K := 0 to 8 do
      Result[I].Values[K] := V[K];
    Result[I].Values[2] := V[2] * DISK_SECTOR_SIZE;
    Result[I].Values[3] := V[3] * DISK_SECTOR_SIZE;
  end;

  { fields from At on: reads_merged, rbytes, rtime, writes, writes_merged,
    wbytes, wtime, _, busy_time }
  procedure AddFields(const Name: string; const Reads: Int64;
    const F: TStringArray; At: Integer);
  begin
    Add(Name, [Reads, ToInt(F[At + 3]), ToInt(F[At + 1]), ToInt(F[At + 5]),
      ToInt(F[At + 2]), ToInt(F[At + 6]), ToInt(F[At]), ToInt(F[At + 4]),
      ToInt(F[At + 8])]);
  end;

  { OK, this is a bit confusing. The format of /proc/diskstats can have 3
    variations.
    On Linux 2.4 each line has always 15 fields, e.g.:
    "3     0   8 hda 8 8 8 8 8 8 8 8 8 8 8"
    On Linux 2.6+ each line *usually* has 14 fields, and the disk name is in
    another position, like this:
    "3    0   hda 8 8 8 8 8 8 8 8 8 8 8"
    ...unless (Linux 2.6) the line refers to a partition instead of a disk,
    in which case the line has less fields (7):
    "3    1   hda1 8 8 8 8"
    4.18+ has 4 fields added:
    "3    0   hda 8 8 8 8 8 8 8 8 8 8 8 0 0 0 0"
    5.5 has 2 more fields. }
  procedure ReadProcfs;
  var
    F: TStringArray;
    S: string;
  begin
    for S in Lines(ReadFile(ProcRoot + '/diskstats')) do
    begin
      F := Fields(S);
      case Length(F) of
        { Linux 2.4 }
        15: AddFields(F[3], ToInt(F[2]), F, 4);
        { Linux 2.6+, line referring to a disk }
        14, 18..MaxInt: AddFields(F[2], ToInt(F[3]), F, 4);
        { Linux 2.6+, line referring to a partition }
        7: Add(F[2], [ToInt(F[3]), ToInt(F[5]), ToInt(F[4]), ToInt(F[6]),
          0, 0, 0, 0, 0]);
      else
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create('not sure how to interpret line ' +
          StringX.PythonReprStr(S + #10));
      end;
    end;
  end;

  { os.walk of one block device }
  procedure Walk(const Dir: string);
  var
    Names, F: TStringArray;
    I: Integer;
    Text: string;
    St: BaseUnix.stat;
  begin
    Names := Os.OsListdir(Dir);
    SortNames(Names);
    for I := 0 to High(Names) do
      if Names[I] = 'stat' then
      begin
        Text := ReadFile(Dir + '/stat');
        F := Fields(Text);
        AddFields(BaseName(Dir), ToInt(F[0]), F, 1);
      end;
    for I := 0 to High(Names) do
      if (FpLStat(Dir + '/' + Names[I], St) = 0) and
        FpS_ISDIR(St.st_mode) then
        Walk(Dir + '/' + Names[I]);
  end;

var
  Names: TStringArray;
  S: string;
begin
  Result := nil;
  if StatExists(ProcRoot + '/diskstats') then
    ReadProcfs
  else if StatExists(SysRoot + '/block') then
  begin
    Names := Os.OsListdir(SysRoot + '/block');
    SortNames(Names);
    for S in Names do
      Walk(SysRoot + '/block/' + S);
  end
  else
    { DOWNPORT: raise -> error code }
    raise EPyNotImplementedError.Create(ProcRoot + '/diskstats nor ' +
      '/sys/block are available on this system');
end;

{ disk_partitions() may return partitions with device == "/dev/root" or
  "rootfs". This class uses different strategies to try to obtain the real
  device path. Resources:
  https://bootlin.com/blog/find-root-device/
  https://www.systutorials.com/how-to-find-the-disk-where-root-is-on-in-bash-
      on-linux/ }
function FindRootDevice(Major, Minor: Int64): string;
var
  Text, S, Needle: string;
  L, F: TStringArray;
  I: Integer;
  A, B: Int64;
begin
  Result := '';
  { ask_proc_partitions }
  if TryReadFile(ProcRoot + '/partitions', Text) then
  begin
    L := Lines(Text);
    for I := 2 to High(L) do
    begin
      F := Fields(L[I]);
      { just for extra safety }
      if (Length(F) >= 4) and TryInt(F[0], A) and TryInt(F[1], B) and
        (A = Major) and (B = Minor) then
      begin
        Result := F[3];
        Break;
      end;
    end;
  end;
  Needle := IntToStr(Major) + ':' + IntToStr(Minor);
  { ask_sys_dev_block }
  if (Result = '') and TryReadFile(SysRoot + '/dev/block/' + Needle +
    '/uevent', Text) then
    for S in Lines(Text) do
      if StartsWith(S, 'DEVNAME=') and (Strip(S) <> 'DEVNAME=') then
      begin
        Result := Copy(Strip(S), 9, MaxInt);
        Break;
      end;
  { ask_sys_class_block }
  if Result = '' then
    for S in SysGlob('/class/block/*/dev') do
      if TryReadFile(SysRoot + S, Text) and (Strip(Text) = Needle) then
      begin
        Result := BaseName(DirName(S));
        Break;
      end;
  if Result = '' then
    Exit;
  Result := DevRoot + '/' + Result;
  if not StatExists(Result) then
    Result := '';
end;

function TLinuxPlatform.DiskPartitions(All: Boolean): TPsDiskPartArray;
var
  Types: TStringList;
  S, MountsPath, Found: string;
  F: Pointer;
  M: PMntEnt;
  P: TPsDiskPart;
  St: BaseUnix.stat;
begin
  Result := nil;
  Types := TStringList.Create;
  try
    Types.CaseSensitive := True;
    if not All then
      for S in Lines(ReadFile(ProcRoot + '/filesystems')) do
        if not StartsWith(Strip(S), 'nodev') then
          Types.Add(Strip(S))
        else if Copy(Strip(S), 6, MaxInt) = #9'zfs' then
          { ignore all lines starting with "nodev" except "nodev zfs" }
          Types.Add('zfs');
    { See: https://github.com/giampaolo/psutil/issues/1307 }
    if (ProcRoot = '/proc') and FileExists('/etc/mtab') then
      MountsPath := '/etc/mtab'
    else
      MountsPath := ProcRoot + '/self/mounts';
    F := c_setmntent(PChar(MountsPath), 'r');
    { DOWNPORT: raise -> error code }
    if F = nil then
      raise PyErrors.PyOSError(c_errno^, StringX.PythonReprStr(MountsPath));
    try
      M := c_getmntent(F);
      while M <> nil do
      begin
        P.Device := StrPas(M^.FsName);
        P.MountPoint := StrPas(M^.Dir);
        P.FsType := StrPas(M^.FsType);
        P.Opts := StrPas(M^.Opts);
        if P.Device = 'none' then
          P.Device := '';
        if (P.Device = '/dev/root') or (P.Device = 'rootfs') then
          if FpStat(PChar('/'), St) = 0 then
          begin
            Found := FindRootDevice(OsPosix.Major(St.st_dev),
              OsPosix.Minor(St.st_dev));
            if Found <> '' then
              P.Device := Found;
          end;
        if All or ((P.Device <> '') and (Types.IndexOf(P.FsType) >= 0)) then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := P;
        end;
        M := c_getmntent(F);
      end;
    finally
      c_endmntent(F);
    end;
  finally
    Types.Free;
  end;
end;

{ ---- sensors ---- }

{ x.split('_')[0] of each, sorted and once }
function SensorBases(const Paths: TStringArray): TStringArray;
var
  I, P: Integer;
begin
  Result := Copy(Paths);
  for I := 0 to High(Result) do
  begin
    P := Pos('_', Result[I]);
    if P > 0 then
      Result[I] := Copy(Result[I], 1, P - 1);
  end;
  Result := Unique(Result);
end;

procedure AppendNames(var List: TStringArray; const More: TStringArray);
var
  I, N: Integer;
begin
  N := Length(List);
  SetLength(List, N + Length(More));
  for I := 0 to High(More) do
    List[N + I] := More[I];
end;

{ puts Item behind the last one of its chip, as a dictionary of lists has
  them }
procedure AddTemperature(var List: TPsTemperatureArray;
  const Item: TPsTemperature);
var
  At, I: Integer;
begin
  At := Length(List);
  for I := 0 to High(List) do
    if List[I].Chip = Item.Chip then
      At := I + 1;
  SetLength(List, Length(List) + 1);
  for I := High(List) downto At + 1 do
    List[I] := List[I - 1];
  List[At] := Item;
end;

procedure AddFan(var List: TPsFanArray; const Item: TPsFan);
var
  At, I: Integer;
begin
  At := Length(List);
  for I := 0 to High(List) do
    if List[I].Chip = Item.Chip then
      At := I + 1;
  SetLength(List, Length(List) + 1);
  for I := High(List) downto At + 1 do
    List[I] := List[I - 1];
  List[At] := Item;
end;

{ Millidegrees }
function TryDegrees(const Path: string; out Value: Double): Boolean;
var
  Text: string;
begin
  Value := 0;
  Result := TryReadFile(SysRoot + Path, Text) and TryFloat(Text, Value);
  Value := Value / 1000.0;
end;

{ Return hardware (CPU and others) temperatures as a dict including hardware
  name, label, current, max and critical temperatures.

  Implementation notes:
  - /sys/class/hwmon looks like the most recent interface to retrieve this
    info, and this implementation relies on it only (old distros will probably
    use something else)
  - lm-sensors on Ubuntu 16.04 relies on /sys/class/hwmon
  - /sys/class/thermal/thermal_zone* is another one but it's more difficult to
    parse }
function TLinuxPlatform.SensorsTemperatures: TPsTemperatureArray;
var
  Bases, Trips: TStringArray;
  Base, S, Text, Kind: string;
  T: TPsTemperature;
  P, I: Integer;
begin
  Result := nil;
  Bases := SysGlob('/class/hwmon/hwmon*/temp*_*');
  { CentOS has an intermediate /device directory:
    https://github.com/giampaolo/psutil/issues/971
    https://github.com/nicolargo/glances/issues/1060 }
  AppendNames(Bases, SysGlob('/class/hwmon/hwmon*/device/temp*_*'));
  Bases := SensorBases(Bases);
  { Only add the coretemp hwmon entries if they're not already in
    /sys/class/hwmon/
    https://github.com/giampaolo/psutil/issues/1708
    https://github.com/giampaolo/psutil/pull/1648 }
  AppendNames(Bases,
    SysGlob('/devices/platform/coretemp.*/hwmon/hwmon*/temp*_*'));
  for Base in Bases do
  begin
    { A lot of things can go wrong here, so let's just skip the whole entry. }
    T := Default(TPsTemperature);
    if not TryDegrees(Base + '_input', T.Current) or
      not TryReadFile(SysRoot + DirName(Base) + '/name', Text) then
      Continue;
    T.Chip := Strip(Text);
    T.HasHigh := TryDegrees(Base + '_max', T.High);
    T.HasCritical := TryDegrees(Base + '_crit', T.Critical);
    if TryReadFile(SysRoot + Base + '_label', Text) then
      T.LabelText := Strip(Text);
    AddTemperature(Result, T);
  end;
  { Indication that no sensors were detected in /sys/class/hwmon/ }
  if Bases <> nil then
    Exit;
  for Base in SysGlob('/class/thermal/thermal_zone*') do
  begin
    T := Default(TPsTemperature);
    if not TryDegrees(Base + '/temp', T.Current) or
      not TryReadFile(SysRoot + Base + '/type', Text) then
      Continue;
    T.Chip := Strip(Text);
    { trip_point_0 out of trip_point_0_type }
    Trips := SysGlob(Base + '/trip_point*');
    for I := 0 to High(Trips) do
    begin
      S := BaseName(Trips[I]);
      P := Pos('_', S, Length('trip_point_') + 1);
      if P > 0 then
        S := Copy(S, 1, P - 1);
      Trips[I] := S;
    end;
    for S in Unique(Trips) do
    begin
      Kind := '';
      if TryReadFile(SysRoot + Base + '/' + S + '_type', Text) then
        Kind := Strip(Text);
      if Kind = 'critical' then
        T.HasCritical := TryDegrees(Base + '/' + S + '_temp', T.Critical)
      else if Kind = 'high' then
        T.HasHigh := TryDegrees(Base + '/' + S + '_temp', T.High);
    end;
    AddTemperature(Result, T);
  end;
end;

function TLinuxPlatform.SensorsFans: TPsFanArray;
var
  Bases: TStringArray;
  Base, Text: string;
  F: TPsFan;
begin
  Result := nil;
  Bases := SysGlob('/class/hwmon/hwmon*/fan*_*');
  { CentOS has an intermediate /device directory:
    https://github.com/giampaolo/psutil/issues/971 }
  if Bases = nil then
    Bases := SysGlob('/class/hwmon/hwmon*/device/fan*_*');
  for Base in SensorBases(Bases) do
  begin
    if not TryReadFile(SysRoot + Base + '_input', Text) then
      Continue;
    F := Default(TPsFan);
    F.Current := ToInt(Text);
    F.Chip := Strip(ReadFile(SysRoot + DirName(Base) + '/name'));
    if TryReadFile(SysRoot + Base + '_label', Text) then
      F.LabelText := Strip(Text);
    AddFan(Result, F);
  end;
end;

{ Implementation note: it appears /sys/class/power_supply/BAT0/ directory
  structure may vary and provide files with the same meaning but under
  different names, see: https://github.com/giampaolo/psutil/issues/966 }
function TLinuxPlatform.SensorsBattery(out Battery: TPsBattery): Boolean;
var
  Power, Root, S, Text: string;
  EnergyNow, PowerNow, EnergyFull, TimeToEmpty, Online: Int64;
  HasEnergyNow, HasPowerNow, HasEnergyFull, HasTime: Boolean;

  { Attempt to read the content of multiple files which may not exist. If none
    of them exist return None. }
  function MultiCat(const Path1, Path2: string; out Value: Int64): Boolean;
  var
    T: string;
  begin
    Value := 0;
    Result := TryReadFile(Path1, T);
    if not Result and (Path2 <> '') then
      Result := TryReadFile(Path2, T);
    { DOWNPORT: raise -> error code }
    if Result and not TryInt(T, Value) then
      raise EPyTypeError.Create('not a number: ' + StringX.PythonReprStr(T));
  end;

begin
  Battery := Default(TPsBattery);
  Power := SysRoot + '/class/power_supply';
  Root := '';
  for S in Os.OsListdir(Power) do
    if (StartsWith(S, 'BAT') or (Pos('battery', LowerCase(S)) > 0)) and
      ((Root = '') or (CompareStr(S, Root) < 0)) then
      { Get the first available battery. Usually this is "BAT0", except some
        rare exceptions: https://github.com/giampaolo/psutil/issues/1238 }
      Root := S;
  if Root = '' then
    Exit(False);
  Root := Power + '/' + Root;
  { Base metrics. }
  HasEnergyNow := MultiCat(Root + '/energy_now', Root + '/charge_now',
    EnergyNow);
  HasPowerNow := MultiCat(Root + '/power_now', Root + '/current_now',
    PowerNow);
  HasEnergyFull := MultiCat(Root + '/energy_full', Root + '/charge_full',
    EnergyFull);
  HasTime := MultiCat(Root + '/time_to_empty_now', '', TimeToEmpty);
  { Percent. If we have energy_full the percentage will be more accurate
    compared to reading /capacity file (float vs. int). }
  if HasEnergyFull and HasEnergyNow then
  begin
    if EnergyFull <> 0 then
      Battery.Percent := 100.0 * EnergyNow / EnergyFull;
  end
  else
  begin
    if not TryReadFile(Root + '/capacity', Text) then
      Exit(False);
    Battery.Percent := ToInt(Text);
    if Battery.Percent = -1 then
      Exit(False);
  end;
  { Is AC power cable plugged in? Note: AC0 is not always available and
    sometimes (e.g. CentOS7) it's called "AC". }
  if MultiCat(Power + '/AC0/online', Power + '/AC/online', Online) then
  begin
    Battery.HasPowerPlugged := True;
    Battery.PowerPlugged := Online = 1;
  end
  else
  begin
    Text := '';
    TryReadFile(Root + '/status', Text);
    Text := LowerCase(Strip(Text));
    Battery.HasPowerPlugged := (Text = 'discharging') or
      (Text = 'charging') or (Text = 'full');
    Battery.PowerPlugged := Battery.HasPowerPlugged and
      (Text <> 'discharging');
  end;
  { Seconds left. Note to self: we may also calculate the charging ETA as per:
    https://github.com/thialfihar/dotfiles/blob/
        013937745fd9050c30146290e8f963d65c0179e6/bin/battery.py#L55 }
  Battery.SecsLeft := POWER_TIME_UNKNOWN;
  if Battery.PowerPlugged then
    Battery.SecsLeft := POWER_TIME_UNLIMITED
  else if HasEnergyNow and HasPowerNow then
  begin
    if PowerNow <> 0 then
      Battery.SecsLeft := Trunc(EnergyNow / Abs(PowerNow) * 3600);
  end
  else if HasTime then
  begin
    Battery.SecsLeft := TimeToEmpty * 60;
    if Battery.SecsLeft < 0 then
      Battery.SecsLeft := POWER_TIME_UNKNOWN;
  end;
  Result := True;
end;

{ ---- other system functions ---- }

{ a text that ends at #0 or at the end of its room }
function RoomText(P: PChar; Size: Integer): string;
var
  N: Integer;
begin
  N := 0;
  while (N < Size) and (P[N] <> #0) do
    Inc(N);
  SetString(Result, P, N);
end;

function TLinuxPlatform.Users: TPsUserArray;
var
  Ut: PUtmpX;
  U: TPsUser;
begin
  Result := nil;
  EnterCriticalSection(UtmpLock);
  try
    if UtmpPath <> '' then
      c_utmpxname(PChar(UtmpPath));
    c_setutxent;
    try
      Ut := c_getutxent;
      while Ut <> nil do
      begin
        if Ut^.Kind = USER_PROCESS then
        begin
          U.Name := RoomText(@Ut^.User[0], SizeOf(Ut^.User));
          { '' is None }
          U.Terminal := RoomText(@Ut^.Line[0], SizeOf(Ut^.Line));
          U.Host := RoomText(@Ut^.Host[0], SizeOf(Ut^.Host));
          if (U.Host = '') or (U.Host = ':0') or (U.Host = ':0.0') then
            U.Host := 'localhost';
          U.Started := Ut^.Sec;
          U.Pid := Ut^.Pid;
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := U;
        end;
        Ut := c_getutxent;
      end;
    finally
      c_endutxent;
    end;
  finally
    LeaveCriticalSection(UtmpLock);
  end;
end;

function TLinuxPlatform.BootTime: Double;
var
  S: string;
begin
  for S in Lines(ReadFile(ProcRoot + '/stat')) do
    if StartsWith(S, 'btime') then
      Exit(ToFloat(Fields(S)[1]));
  { DOWNPORT: raise -> error code }
  raise EPyRuntimeError.Create('line ''btime'' not found in ' + ProcRoot +
    '/stat');
end;

{ ---- processes ---- }

function TLinuxPlatform.NewProcess(APid: Int64): TPsProcessPart;
begin
  Result := TLinuxProcess.Create(APid);
end;

function TLinuxPlatform.Pids: TInt64Array;
begin
  Result := NumbersIn(ProcRoot);
end;

{ Check for the existence of a unix PID. Linux TIDs are not supported (always
  return False). }
function TLinuxPlatform.PidExists(APid: Int64): Boolean;
var
  S, Text: string;
  P: Int64;
begin
  { According to "man 2 kill" PID 0 has a special meaning }
  if (APid <> 0) and (FpKill(APid, 0) <> 0) and
    (fpgeterrno <> ESysEPERM) then
    Exit(False);
  { Linux's apparently does not distinguish between PIDs and TIDs (thread
    IDs). listdir("/proc") won't show any TID (only PIDs) but
    os.stat("/proc/TID") will succeed if TID exists. os.kill() can also be
    passed a TID. This is quite confusing. In here we want to enforce this
    distinction and support PIDs only, see:
    https://github.com/giampaolo/psutil/issues/687 }
  if TryReadFile(ProcRoot + '/' + IntToStr(APid) + '/status', Text) then
    for S in Lines(Text) do
      if StartsWith(S, 'Tgid:') and TryInt(Copy(S, 6, MaxInt), P) then
        { If tgid and pid are the same then we're dealing with a process PID. }
        Exit(P = APid);
  Result := False;
  for P in Pids do
    if P = APid then
      Exit(True);
end;

{ the text after the name in /proc/pid/stat }
procedure SplitStat(const Data: string; out AName: string;
  out F: TStringArray);
var
  A, B: Integer;
begin
  { Process name is between parentheses. It can contain spaces and other
    parentheses. This is taken into account by looking for the first
    occurrence of "(" and the last occurrence of ")". }
  A := Pos('(', Data);
  B := LastDelimiter(')', Data);
  AName := Copy(Data, A + 1, B - A - 1);
  F := Fields(Copy(Data, B + 2, MaxInt));
end;

{ Obtain a pid: ppid dict for all running processes in one shot. Used
  to speed up Process.children(). }
function TLinuxPlatform.PpidMap: TPsPidPairArray;
var
  All: TInt64Array;
  F: TStringArray;
  AName: string;
  I, N: Integer;
begin
  All := Pids;
  Result := nil;
  SetLength(Result, Length(All));
  N := 0;
  for I := 0 to High(All) do
    try
      SplitStat(ReadFile(ProcRoot + '/' + IntToStr(All[I]) + '/stat'), AName,
        F);
      Result[N].Pid := All[I];
      Result[N].Ppid := ToInt(F[1]);
      Inc(N);
    except
      { Note: we should be able to access /stat for all processes aka it's
        unlikely we'll bump into EPERM, which is good. }
      on E: EPyFileNotFoundError do ;
      on E: EPyProcessLookupError do ;
      on E: EPyPermissionError do
        { DOWNPORT: raise -> error code }
        raise EPsAccessDenied.Create(All[I]);
    end;
  SetLength(Result, N);
end;

{ ---- TLinuxProcess ---- }

function TLinuxProcess.Dir: string;
begin
  Result := ProcRoot + '/' + IntToStr(FPid);
end;

{ wrap_exceptions: Decorator which translates bare OSError and IOError
  exceptions into NoSuchProcess and AccessDenied. It returns when the error
  stays as it is }
procedure TLinuxProcess.Fail(E: EPyOSError);
begin
  { DOWNPORT: raise -> error code }
  if E is EPyPermissionError then
    raise EPsAccessDenied.Create(FPid, ProcName);
  if E is EPyProcessLookupError then
  begin
    RaiseIfZombie;
    raise EPsNoSuchProcess.Create(FPid, ProcName);
  end;
  if E is EPyFileNotFoundError then
  begin
    RaiseIfZombie;
    { /proc/PID directory may still exist, but the files within it may not,
      indicating the process is gone, see:
      https://github.com/giampaolo/psutil/issues/2418 }
    if not StatExists(Dir + '/stat') then
      raise EPsNoSuchProcess.Create(FPid, ProcName);
  end;
end;

{ Note: most of the times Linux is able to return info about the process even
  if it's a zombie, and /proc/PID will exist. There are some exceptions
  though, like exe(), cmdline() and memory_maps(). In these cases
  /proc/PID/exe-cmdline-smaps exists but it's empty. Instead of returning a
  "null" value we'll raise an exception. }
function TLinuxProcess.IsZombie: Boolean;
var
  Data, AName: string;
  F: TStringArray;
begin
  Result := False;
  if not TryReadFile(Dir + '/stat', Data) then
    Exit;
  SplitStat(Data, AName, F);
  Result := (F <> nil) and (F[0] = 'Z');
end;

procedure TLinuxProcess.RaiseIfZombie;
begin
  { DOWNPORT: raise -> error code }
  if IsZombie then
    raise EPsZombieProcess.Create(FPid, ProcName, ProcPpid);
end;

{ Raise NSP if the process disappeared on us. }
procedure TLinuxProcess.RaiseIfNotAlive;
begin
  { For those C function who do not raise NSP, possibly returning incorrect or
    incomplete result. DOWNPORT: raise -> error code }
  if not StatExists(Dir) then
    raise PyErrors.PyOSError(fpgeterrno, StringX.PythonReprStr(Dir));
end;

{ the target of a link; '' when the process has none }
function TLinuxProcess.ReadLinkOf(const FileName: string): string;
var
  St: BaseUnix.stat;
begin
  Result := '';
  try
    try
      Result := ReadLink(Dir + '/' + FileName);
    except
      on E: EPyOSError do
      begin
        if ((E is EPyFileNotFoundError) or (E is EPyProcessLookupError)) and
          (FpLStat(Dir, St) = 0) then
        begin
          RaiseIfZombie;
          Exit;
        end;
        raise;
      end;
    end;
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TLinuxProcess.OneshotEnter;
begin
  FOneshot := True;
  FHasStat := False;
  FHasStatus := False;
  FHasSmaps := False;
end;

procedure TLinuxProcess.OneshotExit;
begin
  FOneshot := False;
  FHasStat := False;
  FHasStatus := False;
  FHasSmaps := False;
end;

{ Parse /proc/pid/stat file and return a dict with various process info.
  Using "man proc" as a reference: where "man proc" refers to position N
  always subtract 3 (e.g ppid position 4 in 'man proc' == position 1 in
  here). }
function TLinuxProcess.Stat: TStringArray;
begin
  if not (FOneshot and FHasStat) then
  begin
    try
      SplitStat(ReadFile(Dir + '/stat'), FStatName, FStat);
    except
      on E: EPyOSError do
      begin
        Fail(E);
        raise;
      end;
    end;
    { DOWNPORT: raise -> error code }
    if Length(FStat) < 37 then
      raise EPyIndexError.Create('list index out of range');
    FHasStat := True;
  end;
  Result := FStat;
end;

{ Read /proc/pid/status file and return its content. The return value is
  cached in case oneshot() ctx manager is in use. }
function TLinuxProcess.StatusFile: string;
begin
  if not (FOneshot and FHasStatus) then
  begin
    try
      FStatus := ReadFile(Dir + '/status');
    except
      on E: EPyOSError do
      begin
        Fail(E);
        raise;
      end;
    end;
    FHasStatus := True;
  end;
  Result := FStatus;
end;

function TLinuxProcess.SmapsFile: string;
begin
  if not (FOneshot and FHasSmaps) then
  begin
    try
      FSmaps := Strip(ReadFile(Dir + '/smaps'));
    except
      on E: EPyOSError do
      begin
        Fail(E);
        raise;
      end;
    end;
    FHasSmaps := True;
  end;
  Result := FSmaps;
end;

function TLinuxProcess.Identity: Double;
begin
  if not FHasCTime then
  begin
    { The 'starttime' field in /proc/[pid]/stat is expressed in jiffies (clock
      ticks per second), a relative value which represents the number of clock
      ticks that have passed since the system booted until the process was
      created. It never changes and is unaffected by system clock updates. }
    FCTime := ToFloat(Stat[19]) / ClockTicks;
    FHasCTime := True;
  end;
  Result := FCTime;
end;

function TLinuxProcess.CreateTime: Double;
var
  Computer: TLinuxPlatform;
begin
  Result := Identity;
  { Add the boot time, returning time expressed in seconds since the epoch.
    This is subject to system clock updates. }
  Computer := TLinuxPlatform.Create;
  try
    Result := Result + Computer.BootTime;
  finally
    Computer.Free;
  end;
end;

function TLinuxProcess.Name: string;
begin
  Stat;
  { XXX - gets changed later and probably needs refactoring }
  Result := FStatName;
end;

function TLinuxProcess.Exe: string;
begin
  Result := ReadLinkOf('exe');
end;

function TLinuxProcess.Cwd: string;
begin
  Result := ReadLinkOf('cwd');
end;

{ S.split(Sep) }
function SplitAt(const S: string; Sep: Char): TStringArray;
var
  P, Start, N: Integer;
begin
  N := 1;
  for P := 1 to Length(S) do
    if S[P] = Sep then
      Inc(N);
  Result := nil;
  SetLength(Result, N);
  N := 0;
  Start := 1;
  for P := 1 to Length(S) + 1 do
    if (P > Length(S)) or (S[P] = Sep) then
    begin
      Result[N] := Copy(S, Start, P - Start);
      Inc(N);
      Start := P + 1;
    end;
end;

function TLinuxProcess.CmdLine: TStringArray;
var
  Data: string;
  Sep: Char;
begin
  Result := nil;
  try
    Data := ReadFile(Dir + '/cmdline');
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
  if Data = '' then
  begin
    { may happen in case of zombie process }
    RaiseIfZombie;
    Exit;
  end;
  { 'man proc' states that args are separated by null bytes '\0' and last char
    is supposed to be a null byte. Nevertheless some processes may change
    their cmdline after being started (via setproctitle() or similar), they
    are usually not compliant with this rule and use spaces instead. Google
    Chrome process is an example. See:
    https://github.com/giampaolo/psutil/issues/1179 }
  Sep := ' ';
  if Data[Length(Data)] = #0 then
    Sep := #0;
  if Data[Length(Data)] = Sep then
    SetLength(Data, Length(Data) - 1);
  Result := SplitAt(Data, Sep);
  { Sometimes last char is a null byte '\0' but the args are separated by
    spaces, see: https://github.com/giampaolo/psutil/issues/1179 }
  if (Sep = #0) and (Length(Result) = 1) and (Pos(' ', Data) > 0) then
    Result := SplitAt(Data, ' ');
end;

function TLinuxProcess.Environ: TPsEnviron;
begin
  Result := nil;
  try
    Result := PsTypes.ParseEnvironBlock(ReadFile(Dir + '/environ'), False);
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

{ the device of the terminal, '' without one }
function TLinuxProcess.Terminal: string;
var
  Number: Int64;
  Names: TStringArray;
  I: Integer;
  St: BaseUnix.stat;
begin
  Number := ToInt(Stat[4]);
  Result := '';
  Names := Glob.Glob(DevRoot + '/tty*');
  AppendNames(Names, Glob.Glob(DevRoot + '/pts/*'));
  for I := 0 to High(Names) do
    if (FpStat(Names[I], St) = 0) and (Int64(St.st_rdev) = Number) then
      Result := Names[I];
end;

function TLinuxProcess.Username: string;
var
  Id: TPsIds;
begin
  Id := Uids;
  try
    Result := PwdX.GetPwUid(Id.Real).PwName;
  except
    { the uid can't be resolved by the system }
    on E: EPyKeyError do
      Result := IntToStr(Id.Real);
  end;
end;

{ May not be available on old kernels. }
function TLinuxProcess.IoCounters: TPsIo;
const
  Names: array[0..5] of string = ('syscr', 'syscw', 'read_bytes',
    'write_bytes', 'rchar', 'wchar');
var
  Data, S, Key, Found: string;
  Values: array[0..5] of Int64;
  Has: array[0..5] of Boolean;
  P, I: Integer;
  V: Int64;
begin
  Data := '';
  try
    Data := ReadFile(Dir + '/io');
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
  Found := '';
  for I := 0 to 5 do
  begin
    Values[I] := 0;
    Has[I] := False;
  end;
  for S in Lines(Data) do
  begin
    { https://github.com/giampaolo/psutil/issues/1004 }
    P := Pos(': ', S);
    if P = 0 then
      Continue;
    Key := Strip(Copy(S, 1, P - 1));
    V := ToInt(Copy(S, P + 2, MaxInt));
    if Found <> '' then
      Found := Found + ', ';
    Found := Found + 'b' + StringX.PythonReprStr(Key) + ': ' + IntToStr(V);
    for I := 0 to 5 do
      if Names[I] = Key then
      begin
        Values[I] := V;
        Has[I] := True;
      end;
  end;
  { DOWNPORT: raise -> error code }
  if Found = '' then
    raise EPyRuntimeError.Create(Dir + '/io file was empty');
  for I := 0 to 5 do
    if not Has[I] then
      raise EPyValueError.Create('b' + StringX.PythonReprStr(Names[I]) +
        ' field was not found in ' + Dir + '/io; found fields are {' + Found +
        '}');
  Result := Default(TPsIo);
  Result.ReadCount := Values[0];
  Result.WriteCount := Values[1];
  Result.ReadBytes := Values[2];
  Result.WriteBytes := Values[3];
  Result.ReadChars := Values[4];
  Result.WriteChars := Values[5];
end;

function TLinuxProcess.CpuTimes: TPsProcCpuTimes;
var
  F: TStringArray;
begin
  F := Stat;
  Result.User := ToFloat(F[11]) / ClockTicks;
  Result.System := ToFloat(F[12]) / ClockTicks;
  Result.ChildrenUser := ToFloat(F[13]) / ClockTicks;
  Result.ChildrenSystem := ToFloat(F[14]) / ClockTicks;
  Result.Iowait := 0;
  { https://github.com/giampaolo/psutil/issues/2455 }
  if Length(F) > 39 then
    Result.Iowait := ToFloat(F[39]) / ClockTicks;
end;

{ What CPU the process is on. }
function TLinuxProcess.CpuNum: Integer;
begin
  Result := ToInt(Stat[36]);
end;

{ ---- wait ---- }

{ WIFEXITED status: the exit code, or the signal as a negative number }
function ConvertExitCode(Status: Integer): Int64;
begin
  if Os.WIFEXITED(Status) then
    { Process terminated normally by calling exit(3) or _exit(2), or by
      returning from main(). The return value is the positive integer passed
      to *exit(). }
    Exit(Os.WEXITSTATUS(Status));
  if Os.WIFSIGNALED(Status) then
    { Process exited due to a signal. Return the negative value of that
      signal. }
    Exit(-Os.WTERMSIG(Status));
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('unknown process exit status ' +
    IntToStr(Status));
end;

function KillExists(APid: Int64): Boolean;
begin
  Result := (FpKill(APid, 0) = 0) or (fpgeterrno = ESysEPERM);
end;

{ Wait for a process PID to terminate.

  If the process terminated normally by calling exit(3) or _exit(2), or by
  returning from main(), the return value is the positive integer passed to
  *exit(). If it was terminated by a signal it returns the negated value of
  the signal which caused the termination (e.g. -SIGTERM). If PID is not a
  children of os.getpid() (current process) just wait until the process
  disappears and return None. If PID does not exist at all return None
  immediately. }
function WaitPidPosix(APid: Int64; const Timeout: Double;
  HasTimeout: Boolean; out ExitCode: Int64): Boolean;
var
  Interval, StopAt: Double;
  Status, Flags, Got: Integer;

  { Sleep for some time and return a new increased interval. }
  procedure SleepOrTimeout;
  begin
    { DOWNPORT: raise -> error code }
    if HasTimeout and ((Timeout = 0) or (TimeX.Monotonic >= StopAt)) then
      raise EPsTimeoutExpired.Create(Timeout);
    TimeX.PySleep(Interval);
    Interval := Interval * 2;
    if Interval > 0.04 then
      Interval := 0.04;
  end;

begin
  ExitCode := 0;
  Interval := 0.0001;
  Flags := 0;
  if HasTimeout then
    Flags := WNOHANG;
  StopAt := TimeX.Monotonic + Timeout;
  { See: https://linux.die.net/man/2/waitpid }
  while True do
  begin
    try
      Got := Os.OsWaitpid(APid, Flags, Status);
    except
      on E: EPyChildProcessError do
      begin
        { This has two meanings:
          - PID is not a child of os.getpid() in which case we keep polling
            until it's gone
          - PID never existed in the first place
          In both cases we'll eventually return None as we can't determine
          its exit status code. }
        while KillExists(APid) do
          SleepOrTimeout;
        Exit(False);
      end;
    end;
    if Got <> 0 then
    begin
      ExitCode := ConvertExitCode(Status);
      Exit(True);
    end;
    { WNOHANG flag was used and PID is still running. }
    SleepOrTimeout;
  end;
end;

{ Wait for PID to terminate using pidfd_open() + poll(). Linux >= 5.3. }
function TLinuxProcess.Wait(const Timeout: Double; HasTimeout: Boolean;
  out ExitCode: Int64): Boolean;
var
  Fd: Integer;
  P: TPollFd;
  Left, Got, Ended: Integer;
  StopAt: Double;
begin
  ExitCode := 0;
  Result := False;
  try
    Fd := -1;
    try
      Fd := OsPosix.PidFdOpen(FPid);
    except
      { ESRCH is no such process; EMFILE, ENFILE: too many open files; ENODEV:
        anonymous inode filesystem not supported; ENOSYS: an older kernel }
      on E: EPyOSError do ;
    end;
    if Fd < 0 then
      Exit(WaitPidPosix(FPid, Timeout, HasTimeout, ExitCode));
    try
      { poll() / select() have the advantage of not requiring any extra file
        descriptor, contrarily to epoll() / kqueue(). select() crashes if
        process opens > 1024 FDs, so we use poll(). }
      StopAt := TimeX.Monotonic + Timeout;
      Left := -1;
      if HasTimeout then
        if Timeout > MaxInt / 1000 then
          Left := MaxInt
        else
          Left := Trunc(Timeout * 1000);
      repeat
        P.Fd := Fd;
        P.Events := POLLIN;
        P.Revents := 0;
        { wait }
        Got := FpPoll(@P, 1, Left);
        if (Got < 0) and (fpgeterrno = ESysEINTR) then
        begin
          if HasTimeout then
          begin
            Left := 0;
            if StopAt > TimeX.Monotonic then
              Left := Trunc((StopAt - TimeX.Monotonic) * 1000);
          end;
        end
        else if Got < 0 then
          { DOWNPORT: raise -> error code }
          raise PyErrors.PyOSError(fpgeterrno);
      until Got >= 0;
      { DOWNPORT: raise -> error code }
      if Got = 0 then
        raise EPsTimeoutExpired.Create(Timeout);
      try
        Os.OsWaitpid(FPid, 0, Ended);
        ExitCode := ConvertExitCode(Ended);
        Result := True;
      except
        { PID is not a child of os.getpid(). }
        on E: EPyChildProcessError do
          Result := WaitPidPosix(FPid, Timeout, HasTimeout, ExitCode);
      end;
    finally
      FpClose(Fd);
    end;
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

{ ---- memory of a process ---- }

{ ============================================================
  | FIELD  | DESCRIPTION                         | AKA  | TOP  |
  ============================================================
  | rss    | resident set size                   |      | RES  |
  | vms    | total program size                  | size | VIRT |
  | shared | shared pages (from shared mappings) |      | SHR  |
  | text   | text ('code')                       | trs  | CODE |
  | lib    | library (unused in Linux 2.6)       | lrs  |      |
  | data   | data + stack                        | drs  | DATA |
  | dirty  | dirty pages (unused in Linux 2.6)   | dt   |      |
  ============================================================ }
function TLinuxProcess.MemoryInfo: TPsMemory;
var
  F: TStringArray;
begin
  F := nil;
  try
    F := Fields(ReadFile(Dir + '/statm'));
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
  { DOWNPORT: raise -> error code }
  if Length(F) < 7 then
    raise EPyValueError.Create('not enough values to unpack (expected 7, ' +
      'got ' + IntToStr(Length(F)) + ')');
  Result := Default(TPsMemory);
  Result.Vms := ToInt(F[0]) * PageSize;
  Result.Rss := ToInt(F[1]) * PageSize;
  Result.Shared := ToInt(F[2]) * PageSize;
  Result.Text := ToInt(F[3]) * PageSize;
  Result.Lib := ToInt(F[4]) * PageSize;
  Result.Data := ToInt(F[5]) * PageSize;
  Result.Dirty := ToInt(F[6]) * PageSize;
end;

{ /proc/pid/smaps_rollup was added to Linux in 2017. Faster than /proc/pid/
  smaps. It reports higher PSS than */smaps (from 1k up to 200k higher; tested
  against all processes). }
procedure TLinuxProcess.SmapsRollup(out Uss, Pss, Swap: Int64);
var
  S: string;
begin
  Uss := 0;
  Pss := 0;
  Swap := 0;
  for S in Lines(ReadFile(Dir + '/smaps_rollup')) do
    if StartsWith(S, 'Private_') then
      { Private_Clean, Private_Dirty, Private_Hugetlb }
      Inc(Uss, ToInt(Fields(S)[1]) * 1024)
    else if StartsWith(S, 'Pss:') then
      Pss := ToInt(Fields(S)[1]) * 1024
    else if StartsWith(S, 'Swap:') then
      Swap := ToInt(Fields(S)[1]) * 1024;
end;

{ /proc/pid/smaps does not exist on kernels < 2.6.14 or if CONFIG_MMU kernel
  configuration option is not enabled.

  Note: using 3 regexes is faster than reading the file line by line. You
  might be tempted to calculate USS by subtracting the "shared" value from the
  "resident" value in /proc/<pid>/statm. But at least on Linux, statm doesn't
  count some pages which are shared, so it isn't exact. }
procedure TLinuxProcess.SmapsSums(out Uss, Pss, Swap: Int64);
var
  L, F: TStringArray;
  I: Integer;
begin
  Uss := 0;
  Pss := 0;
  Swap := 0;
  L := Lines(SmapsFile);
  for I := 1 to High(L) do
    if StartsWith(L[I], 'Private') or StartsWith(L[I], 'Pss:') or
      StartsWith(L[I], 'Swap:') then
    begin
      F := Fields(L[I]);
      if Length(F) < 2 then
        Continue;
      if L[I][2] = 'r' then
        Inc(Uss, ToInt(F[1]) * 1024)
      else if L[I][1] = 'P' then
        Inc(Pss, ToInt(F[1]) * 1024)
      else
        Inc(Swap, ToInt(F[1]) * 1024);
    end;
end;

function TLinuxProcess.MemoryFullInfo: TPsMemory;
var
  Uss, Pss, Swap: Int64;
begin
  try
    try
      SmapsRollup(Uss, Pss, Swap);
    except
      on E: EPyOSError do
      begin
        if not (E is EPyFileNotFoundError) and
          not (E is EPyProcessLookupError) then
          raise;
        SmapsSums(Uss, Pss, Swap);
      end;
    end;
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
  Result := MemoryInfo;
  Result.Uss := Uss;
  Result.Pss := Pss;
  Result.Swap := Swap;
end;

{ Return process's mapped memory regions as a list of named tuples. Fields are
  explained in 'man proc'; here is an updated (Apr 2012) version:
  https://github.com/torvalds/linux/blob/master/Documentation/filesystems/
      proc.rst }
function TLinuxProcess.MemoryMaps: TPsMemoryMapArray;
var
  Data: string;
  L, F: TStringArray;
  I, N: Integer;
  V: Int64;
begin
  Result := nil;
  Data := SmapsFile;
  { Note: smaps file can be empty for certain processes or for zombies. }
  if Data = '' then
  begin
    RaiseIfZombie;
    Exit;
  end;
  L := Lines(Data);
  N := 0;
  for I := 0 to High(L) do
  begin
    F := Fields(L[I], 5);
    if (I = 0) or not EndsWith(F[0], ':') then
    begin
      { new block section }
      { DOWNPORT: raise -> error code }
      if Length(F) < 5 then
        raise EPyValueError.Create('don''t know how to interpret line ' +
          'b' + StringX.PythonReprStr(L[I]));
      if N = Length(Result) then
        SetLength(Result, N * 2 + 16);
      { as in psutil a field that a block does not have keeps the value of
        the block before; a kernel writes them all }
      if N > 0 then
        Result[N] := Result[N - 1];
      Result[N].Addr := F[0];
      Result[N].Perms := F[1];
      Result[N].Path := '[anon]';
      if Length(F) > 5 then
      begin
        Result[N].Path := Strip(F[5]);
        try
          if EndsWith(Result[N].Path, ' (deleted)') and
            not PathExistsStrict(Result[N].Path) then
            SetLength(Result[N].Path, Length(Result[N].Path) - 10);
        except
          on E: EPyOSError do
          begin
            Fail(E);
            raise;
          end;
        end;
      end;
      Inc(N);
      Continue;
    end;
    if (Length(F) < 2) or not TryInt(F[1], V) then
    begin
      { see issue #369 }
      if StartsWith(F[0], 'VmFlags:') then
        Continue;
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('don''t know how to interpret line b' +
        StringX.PythonReprStr(L[I]));
    end;
    V := V * 1024;
    case F[0] of
      'Rss:': Result[N - 1].Rss := V;
      'Size:': Result[N - 1].Size := V;
      'Pss:': Result[N - 1].Pss := V;
      'Shared_Clean:': Result[N - 1].SharedClean := V;
      'Shared_Dirty:': Result[N - 1].SharedDirty := V;
      'Private_Clean:': Result[N - 1].PrivateClean := V;
      'Private_Dirty:': Result[N - 1].PrivateDirty := V;
      'Referenced:': Result[N - 1].Referenced := V;
      'Anonymous:': Result[N - 1].Anonymous := V;
      'Swap:': Result[N - 1].Swap := V;
    end;
  end;
  SetLength(Result, N);
end;

{ ---- out of /proc/pid/status ---- }

function TLinuxProcess.NumCtxSwitches: TPsCtxSwitches;
var
  Data: string;
  From: Integer;
begin
  Data := StatusFile;
  From := 1;
  { DOWNPORT: raise -> error code }
  if not NumberAfter(Data, 'ctxt_switches:'#9, From, Result.Voluntary) then
    raise EPyNotImplementedError.Create('''voluntary_ctxt_switches'' and' +
      ' ''nonvoluntary_ctxt_switches''lines were not found in ' + Dir +
      '/status; the kernel is probably older than 2.6.23');
  if not NumberAfter(Data, 'ctxt_switches:'#9, From, Result.Involuntary) then
    raise EPyIndexError.Create('list index out of range');
end;

{ Using a re is faster than iterating over file line by line. }
function TLinuxProcess.NumThreads: Integer;
var
  From: Integer;
  V: Int64;
begin
  From := 1;
  { DOWNPORT: raise -> error code }
  if not NumberAfter(StatusFile, 'Threads:'#9, From, V) then
    raise EPyIndexError.Create('list index out of range');
  Result := V;
end;

function TLinuxProcess.StatusIds(const Key: string): TPsIds;
var
  S: string;
  F: TStringArray;
begin
  for S in Lines(StatusFile) do
    if StartsWith(S, Key) then
    begin
      F := Fields(S);
      if Length(F) > 3 then
      begin
        Result.Real := ToInt(F[1]);
        Result.Effective := ToInt(F[2]);
        Result.Saved := ToInt(F[3]);
        Exit;
      end;
    end;
  { DOWNPORT: raise -> error code }
  raise EPyIndexError.Create('list index out of range');
end;

function TLinuxProcess.Uids: TPsIds;
begin
  Result := StatusIds('Uid:'#9);
end;

function TLinuxProcess.Gids: TPsIds;
begin
  Result := StatusIds('Gid:'#9);
end;

function TLinuxProcess.Status: string;
var
  F: TStringArray;
begin
  F := Stat;
  case F[0] of
    'R': Result := STATUS_RUNNING;
    'S': Result := STATUS_SLEEPING;
    'D': Result := STATUS_DISK_SLEEP;
    'T': Result := STATUS_STOPPED;
    't': Result := STATUS_TRACING_STOP;
    'Z': Result := STATUS_ZOMBIE;
    'X', 'x': Result := STATUS_DEAD;
    'K': Result := STATUS_WAKE_KILL;
    'W': Result := STATUS_WAKING;
    'I': Result := STATUS_IDLE;
    'P': Result := STATUS_PARKED;
  else
    { XXX is '?' legit? (we're not supposed to return it anyway) }
    Result := '?';
  end;
end;

function TLinuxProcess.Ppid: Int64;
begin
  Result := ToInt(Stat[1]);
end;

{ ---- threads, priorities, limits ---- }

function TLinuxProcess.Threads: TPsThreadArray;
var
  Names, F: TStringArray;
  AName, Data: string;
  I, N: Integer;
  Gone: Boolean;
begin
  Result := nil;
  try
    Names := Os.OsListdir(Dir + '/task');
    SortNames(Names);
    SetLength(Result, Length(Names));
    N := 0;
    Gone := False;
    for I := 0 to High(Names) do
    begin
      try
        Data := ReadFile(Dir + '/task/' + Names[I] + '/stat');
      except
        { no such file or directory or no such process; it means thread
          disappeared on us }
        on E: EPyOSError do
        begin
          if not (E is EPyFileNotFoundError) and
            not (E is EPyProcessLookupError) then
            raise;
          Gone := True;
          Continue;
        end;
      end;
      SplitStat(Data, AName, F);
      Result[N].Id := ToInt(Names[I]);
      Result[N].UserTime := ToFloat(F[11]) / ClockTicks;
      Result[N].SystemTime := ToFloat(F[12]) / ClockTicks;
      Inc(N);
    end;
    SetLength(Result, N);
    if Gone then
      RaiseIfNotAlive;
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

{ Use C implementation }
function TLinuxProcess.NiceGet: Integer;
begin
  Result := 0;
  try
    Result := OsPosix.GetPriority(OsPosix.PRIO_PROCESS, FPid);
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TLinuxProcess.NiceSet(Value: Integer);
begin
  try
    OsPosix.SetPriority(OsPosix.PRIO_PROCESS, FPid, Value);
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TLinuxProcess.CpuAffinityGet: TIntArray;
begin
  Result := nil;
  try
    Result := OsPosix.SchedGetAffinity(FPid);
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

{ the processors of the computer: 0, 1, ... }
function AllCpus: TIntArray;
var
  Computer: TLinuxPlatform;
  I: Integer;
begin
  Computer := TLinuxPlatform.Create;
  try
    Result := nil;
    SetLength(Result, Length(Computer.PerCpuTimes));
    for I := 0 to High(Result) do
      Result[I] := I;
  finally
    Computer.Free;
  end;
end;

function TLinuxProcess.EligibleCpus: TIntArray;
var
  Data: string;
  From, I: Integer;
  A, B: Int64;
begin
  { See: https://github.com/giampaolo/psutil/issues/956 }
  Data := StatusFile;
  From := 1;
  if NumberAfter(Data, 'Cpus_allowed_list:'#9, From, A) and
    (Copy(Data, From, 1) = '-') then
  begin
    I := From;
    if NumberAfter(Data, '-', I, B) and (I > From + 1) then
    begin
      Result := nil;
      SetLength(Result, B - A + 1);
      for I := 0 to High(Result) do
        Result[I] := A + I;
      Exit;
    end;
  end;
  Result := AllCpus;
end;

function ListRepr(const List: TIntArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(List) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + IntToStr(List[I]);
  end;
  Result := Result + ']';
end;

function InList(const List: TIntArray; Value: Integer): Boolean;
var
  V: Integer;
begin
  Result := False;
  for V in List do
    if V = Value then
      Exit(True);
end;

procedure TLinuxProcess.CpuAffinitySet(const Cpus: TIntArray);
var
  Eligible, All: TIntArray;
  Cpu: Integer;
begin
  try
    try
      OsPosix.SchedSetAffinity(FPid, Cpus);
    except
      on E: Exception do
      begin
        if not (E is EPyValueError) and
          not ((E is EPyOSError) and (EPyOSError(E).Errno = ESysEINVAL)) then
          raise;
        Eligible := EligibleCpus;
        All := AllCpus;
        for Cpu in Cpus do
        begin
          { DOWNPORT: raise -> error code }
          if not InList(All, Cpu) then
            raise EPyValueError.Create('invalid CPU ' + IntToStr(Cpu) +
              '; choose between ' + ListRepr(Eligible));
          if not InList(Eligible, Cpu) then
            raise EPyValueError.Create('CPU number ' + IntToStr(Cpu) +
              ' is not eligible; choose between ' + ListRepr(Eligible));
        end;
        raise;
      end;
    end;
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

{ only starting from kernel 2.6.13 }
function TLinuxProcess.IoNiceGet: TPsIoNice;
var
  V: clong;
begin
  Result := Default(TPsIoNice);
  try
    V := c_syscall(NR_IOPRIO_GET, IOPRIO_WHO_PROCESS, FPid, 0);
    { DOWNPORT: raise -> error code }
    if V = -1 then
      raise PyErrors.PyOSError(c_errno^);
    Result.IoClass := V shr IOPRIO_CLASS_SHIFT;
    Result.Value := V and (1 shl IOPRIO_CLASS_SHIFT - 1);
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TLinuxProcess.IoNiceSet(IoClass, Value: Integer);
const
  Names: array[0..3] of string = ('NONE', 'RT', 'BE', 'IDLE');
begin
  { DOWNPORT: raise -> error code }
  if (Value <> 0) and
    ((IoClass = IOPRIO_CLASS_IDLE) or (IoClass = IOPRIO_CLASS_NONE)) then
    raise EPyValueError.Create('<IOPriority.IOPRIO_CLASS_' + Names[IoClass] +
      ': ' + IntToStr(IoClass) + '> ioclass accepts no value');
  if (Value < 0) or (Value > 7) then
    raise EPyValueError.Create('value not in 0-7 range');
  try
    if c_syscall(NR_IOPRIO_SET, IOPRIO_WHO_PROCESS, FPid,
      IoClass shl IOPRIO_CLASS_SHIFT or Value) = -1 then
      raise PyErrors.PyOSError(c_errno^);
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

{ If pid is 0 prlimit() applies to the calling process and we don't want that.
  We should never get here though as PID 0 is not supported on Linux. }
procedure CheckLimit(APid: Int64; Resource: Integer);
begin
  { DOWNPORT: raise -> error code }
  if APid = 0 then
    raise EPyValueError.Create('can''t use prlimit() against PID 0 process');
  if (Resource < 0) or (Resource > RLIMIT_RTTIME) then
    raise EPyValueError.Create('invalid resource specified');
end;

procedure TLinuxProcess.RLimitGet(Resource: Integer; out Soft, Hard: Int64);
var
  L: TRLimit64;
begin
  Soft := 0;
  Hard := 0;
  CheckLimit(FPid, Resource);
  try
    { DOWNPORT: raise -> error code }
    if c_prlimit(FPid, Resource, nil, @L) <> 0 then
      raise PyErrors.PyOSError(c_errno^);
    Soft := Int64(L.Cur);
    Hard := Int64(L.Max);
  except
    on E: EPyOSError do
    begin
      if E.Errno = ESysENOSYS then
        { I saw this happening on Travis:
          https://travis-ci.org/giampaolo/psutil/jobs/51368273 }
        RaiseIfZombie;
      Fail(E);
      raise;
    end;
  end;
end;

procedure TLinuxProcess.RLimitSet(Resource: Integer; Soft, Hard: Int64);
var
  L: TRLimit64;
begin
  CheckLimit(FPid, Resource);
  L.Cur := QWord(Soft);
  L.Max := QWord(Hard);
  try
    if c_prlimit(FPid, Resource, @L, nil) <> 0 then
    begin
      { DOWNPORT: raise -> error code }
      if c_errno^ = ESysEINVAL then
        raise EPyValueError.Create('current limit exceeds maximum limit');
      raise PyErrors.PyOSError(c_errno^);
    end;
  except
    on E: EPyOSError do
    begin
      if E.Errno = ESysENOSYS then
        RaiseIfZombie;
      Fail(E);
      raise;
    end;
  end;
end;

{ ---- files and connections ---- }

{ Convert file's open() flags into a readable string. Used by
  Process.open_files(). }
function FileFlagsToMode(Flags: Integer): string;
begin
  case Flags and 3 of
    O_RDONLY: Result := 'r';
    O_WRONLY: Result := 'w';
    O_RDWR: Result := 'w+';
  else
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('3');
  end;
  if (Flags and O_APPEND <> 0) and (Result[1] = 'w') then
    Result[1] := 'a';
  if Result = 'w+' then
    Result := 'r+';
end;

function Octal(const S: string): Int64;
var
  C: Char;
begin
  Result := 0;
  for C in S do
    if C in ['0'..'7'] then
      Result := Result * 8 + Ord(C) - Ord('0');
end;

function TLinuxProcess.OpenFiles: TPsOpenFileArray;
var
  Fds: TInt64Array;
  I, N: Integer;
  Gone: Boolean;
  Path: string;
  L: TStringArray;
begin
  Result := nil;
  try
    Fds := NumbersIn(Dir + '/fd');
    Gone := False;
    N := 0;
    for I := 0 to High(Fds) do
      try
        Path := ReadLink(Dir + '/fd/' + IntToStr(Fds[I]));
        { If path is not an absolute there's no way to tell whether it's a
          regular file or not, so we skip it. A regular file is always supposed
          to be have an absolute path though. }
        if not StartsWith(Path, '/') or not IsFileStrict(Path) then
          Continue;
        { Get file position and flags. }
        L := Lines(ReadFile(Dir + '/fdinfo/' + IntToStr(Fds[I])));
        if Length(L) < 2 then
          Continue;
        SetLength(Result, N + 1);
        Result[N].Path := Path;
        Result[N].Fd := Fds[I];
        Result[N].Position := ToInt(Fields(L[0])[1]);
        Result[N].Flags := Octal(Fields(L[1])[1]);
        Result[N].Mode := FileFlagsToMode(Result[N].Flags);
        Inc(N);
      except
        on E: EPyOSError do
          if (E is EPyFileNotFoundError) or (E is EPyProcessLookupError) then
            { ENOENT == file which is gone in the meantime }
            Gone := True
          else if (E.Errno <> ESysEINVAL) and
            (E.Errno <> ESysENAMETOOLONG) then
            { not a link, or the file name is too long }
            raise;
      end;
    if Gone then
      RaiseIfNotAlive;
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TLinuxProcess.NetConnections(
  const Kind: string): TPsConnectionArray;
begin
  Result := nil;
  try
    Result := Retrieve(Kind, FPid);
    RaiseIfNotAlive;
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TLinuxProcess.NumFds: Integer;
begin
  Result := 0;
  try
    Result := Length(Os.OsListdir(Dir + '/fd'));
  except
    on E: EPyOSError do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

{ ---- signals ---- }

procedure TLinuxProcess.SendSignal(Sig: Integer);
begin
  { DOWNPORT: raise -> error code }
  if FPid = 0 then
    raise EPyValueError.Create('preventing sending signal to process with ' +
      'PID 0 as it would affect every process in the process group of the ' +
      'calling process (os.getpid()) instead of PID 0');
  if FpKill(FPid, Sig) = 0 then
    Exit;
  case fpgeterrno of
    ESysESRCH: raise EPsNoSuchProcess.Create(FPid, ProcName);
    ESysEPERM, ESysEACCES: raise EPsAccessDenied.Create(FPid, ProcName);
  else
    raise PyErrors.PyOSError(fpgeterrno);
  end;
end;

procedure TLinuxProcess.Suspend;
begin
  SendSignal(SIGSTOP);
end;

procedure TLinuxProcess.Resume;
begin
  SendSignal(SIGCONT);
end;

procedure TLinuxProcess.Terminate;
begin
  SendSignal(SIGTERM);
end;

procedure TLinuxProcess.Kill;
begin
  SendSignal(SIGKILL);
end;

initialization
  InitCriticalSection(UtmpLock);
  ClockTicks := OsPosix.Sysconf('SC_CLK_TCK');
  PageSize := OsPosix.Sysconf('SC_PAGE_SIZE');

finalization
  DoneCriticalSection(UtmpLock);

{$ENDIF}

end.
