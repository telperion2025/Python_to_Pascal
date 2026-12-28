program test_PsUtil;

{ Tests of PsUtil: recorded /proc and /sys folders of Linux against what the
  real psutil 7.2.2 reads out of them (src/psutil_goldens.py), and this
  computer and its processes, on Linux and Windows. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads, BaseUnix,{$ENDIF}
  {$IFDEF LINUX}PsLinux,{$ENDIF}
  {$IFDEF WINDOWS}Windows, PsWindows,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, Json, Os, Shutil, Subprocess, SocketX,
  TimeX, TestKit, PsTypes, PsUtil;

const
  {$I psutil_goldens.inc}

type
  TGoneCounter = class
    Count: Integer;
    procedure Gone(Proc: TPsProcess);
  end;

var
  F: TStringArray;
  Root, Folder: string;

procedure TGoneCounter.Gone(Proc: TPsProcess);
begin
  if Proc.Pid > 0 then
    Inc(Count);
end;

{ ---- the text of a value, as in src/psutil_goldens.py ---- }

function Esc(const S: string): string;
var
  C: Char;
  T: string;
begin
  T := S;
  if Root <> '' then
    T := StringReplace(S, Root, '@', [rfReplaceAll]);
  Result := '';
  for C in T do
    if (C = '\') or (C < ' ') or (C > '~') then
      Result := Result + '\x' + LowerCase(HexStr(Ord(C), 2))
    else
      Result := Result + C;
end;

function Unesc(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = '\' then
    begin
      Result := Result + Chr(StrToInt('$' + System.Copy(S, I + 2, 2)));
      Inc(I, 4);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function N(V: Int64): string;
begin
  Result := IntToStr(V);
end;

function D(const V: Double): string;
begin
  Result := Json.PythonFloatRepr(V);
end;

function B(V: Boolean): string;
begin
  Result := BoolToStr(V, 'True', 'False');
end;

{ '' is None }
function OrNone(const S: string): string;
begin
  Result := Esc(S);
  if S = '' then
    Result := 'None';
end;

{ (a,b) }
function T(const Items: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + Items[I];
  end;
  Result := '(' + Result + ')';
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := E.ClassName;
  Result := 'error: ' + Result + ': ' + Esc(E.Message);
end;

procedure SplitTabs(const S: string);
var
  P, Start, Count: Integer;
begin
  F := nil;
  Count := 0;
  Start := 1;
  for P := 1 to Length(S) + 1 do
    if (P > Length(S)) or (S[P] = #9) then
    begin
      SetLength(F, Count + 1);
      F[Count] := System.Copy(S, Start, P - Start);
      Inc(Count);
      Start := P + 1;
    end;
end;

{ the numbers of a dict of tuples }
function ToCounters(const S: string): TPsCountersArray;
var
  Items, Numbers: TStringArray;
  I, K, P: Integer;
begin
  Result := nil;
  if S = '{}' then
    Exit;
  Items := System.Copy(S, 2, Length(S) - 2).Split([';']);
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
  begin
    P := Pos('=', Items[I]);
    Result[I].Name := System.Copy(Items[I], 1, P - 1);
    Numbers := System.Copy(Items[I], P + 2, Length(Items[I]) - P - 2)
      .Split([',']);
    SetLength(Result[I].Values, Length(Numbers));
    for K := 0 to High(Numbers) do
      Result[I].Values[K] := StrToInt64(Numbers[K]);
  end;
end;

function CountersText(const C: TPsCountersArray): string;
var
  I, K: Integer;
  V: TStringArray;
begin
  Result := '';
  for I := 0 to High(C) do
  begin
    V := nil;
    SetLength(V, Length(C[I].Values));
    for K := 0 to High(V) do
      V[K] := N(C[I].Values[K]);
    if I > 0 then
      Result := Result + ';';
    Result := Result + C[I].Name + '=' + T(V);
  end;
  Result := '{' + Result + '}';
end;

function LinuxTimes(const C: TPsCpuTimes; Count: Integer): string;
var
  V: TStringArray;
begin
  V := TStringArray.Create(D(C.User), D(C.Nice), D(C.System), D(C.Idle),
    D(C.Iowait), D(C.Irq), D(C.Softirq), D(C.Steal), D(C.Guest),
    D(C.GuestNice));
  SetLength(V, Count);
  Result := T(V);
end;

function ToLinuxTimes(const S: string): TPsCpuTimes;
var
  V: TStringArray;

  function At(I: Integer): Double;
  var
    Code: Integer;
  begin
    Val(V[I], Result, Code);
    if Code <> 0 then
      raise Exception.Create('bad number ' + V[I]);
  end;

begin
  Result := Default(TPsCpuTimes);
  V := System.Copy(S, 2, Length(S) - 2).Split([',']);
  Result.User := At(0);
  Result.Nice := At(1);
  Result.System := At(2);
  Result.Idle := At(3);
  Result.Iowait := At(4);
  Result.Irq := At(5);
  Result.Softirq := At(6);
  Result.Steal := At(7);
  Result.Guest := At(8);
  Result.GuestNice := At(9);
end;

function EnvironText(const E: TPsEnviron): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(E) do
  begin
    if I > 0 then
      Result := Result + ';';
    Result := Result + Esc(E[I].Name) + '=' + Esc(E[I].Value);
  end;
  Result := '{' + Result + '}';
end;

{ ---- functions that need no Linux ---- }

{$IFDEF WINDOWS}
function WindowsTimes(const C: TPsCpuTimes): string;
begin
  Result := T([D(C.User), D(C.System), D(C.Idle), D(C.Interrupt), D(C.Dpc)]);
end;

function ToWindowsTimes(const S: string): TPsCpuTimes;
begin
  { user, system, idle, interrupt, dpc in the places of the first five }
  Result := ToLinuxTimes(System.Copy(S, 1, Length(S) - 1) + ',0,0,0,0,0)');
  Result.Dpc := Result.Iowait;
  Result.Interrupt := Result.Idle;
  Result.Idle := Result.System;
  Result.System := Result.Nice;
  Result.Nice := 0;
  Result.Iowait := 0;
end;
{$ENDIF}

function DriveOf(const Device: string): string;
begin
  case Device of
    '\Device\HarddiskVolume1': Result := 'C:';
    '\Device\HarddiskVolume12': Result := 'D:';
  else
    Result := '';
  end;
end;

function PlainText: string;
var
  E: EPsError;
  Pid, Ppid: Int64;
  Name: string;
begin
  case F[0] of
    {$IFNDEF WINDOWS}
    'percent':
      begin
        CheckStr(F[3],
          D(PsUtil.PercentBetween(ToLinuxTimes(F[1]), ToLinuxTimes(F[2]))),
          'cpu_percent ' + F[1] + F[2]);
        Result := LinuxTimes(PsUtil.TimesPercentBetween(ToLinuxTimes(F[1]),
          ToLinuxTimes(F[2])), 10);
      end;
    {$ELSE}
    'percent_win':
      begin
        CheckStr(F[3], D(PsUtil.PercentBetween(ToWindowsTimes(F[1]),
          ToWindowsTimes(F[2]))), 'cpu_percent ' + F[1] + F[2]);
        Result := WindowsTimes(PsUtil.TimesPercentBetween(
          ToWindowsTimes(F[1]), ToWindowsTimes(F[2])));
      end;
    {$ENDIF}
    'dos_path': Result := PsTypes.ConvertDosPath(F[1], @DriveOf);
    'usage_percent':
      Result := D(PsTypes.UsagePercent(StrToInt64(F[1]), StrToInt64(F[2])));
    'environ':
      begin
        CheckStr(F[2],
          EnvironText(PsTypes.ParseEnvironBlock(Unesc(F[1]), False)),
          'environ ' + F[1]);
        Result := EnvironText(PsTypes.ParseEnvironBlock(Unesc(F[1]), True));
      end;
    'exception':
      begin
        Pid := -1;
        Ppid := 0;
        Name := '';
        if F[3] <> 'None' then
          Name := F[3];
        case F[1] of
          'NoSuchProcess', 'AccessDenied':
            begin
              Pid := StrToInt64(F[2]);
              if F[4] = 'None' then
                F[4] := '';
              if F[1] = 'NoSuchProcess' then
                E := EPsNoSuchProcess.Create(Pid, Name, F[4])
              else
                E := EPsAccessDenied.Create(Pid, Name, F[4]);
            end;
          'ZombieProcess':
            begin
              if F[4] <> 'None' then
                Ppid := StrToInt64(F[4]);
              if F[5] = 'None' then
                F[5] := '';
              E := EPsZombieProcess.Create(StrToInt64(F[2]), Name, Ppid,
                F[5]);
            end;
        else
          if F[3] <> 'None' then
            Pid := StrToInt64(F[3]);
          if F[4] = 'None' then
            F[4] := '';
          E := EPsTimeoutExpired.Create(StrToInt64(F[2][1]) +
            Ord(F[2] = '2.5') * 0.5, Pid, F[4]);
        end;
        CheckStr(F[6], Esc(E.Message), 'str ' + F[1]);
        Result := Esc(E.Repr);
        E.Free;
      end;
  else
    Result := '?';
  end;
end;

{$IFDEF LINUX}
{ ---- the recorded folders ---- }

function TextLess(const A, B: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(A) do
  begin
    if I > Length(B) then
      Exit(False);
    if A[I] <> B[I] then
      Exit(A[I] < B[I]);
  end;
  Result := Length(A) < Length(B);
end;

{ T(sorted(Items)) }
function SortedText(const Items: array of string): string;
var
  V: TStringArray;
  I, K: Integer;
begin
  V := nil;
  SetLength(V, Length(Items));
  for I := 0 to High(Items) do
  begin
    K := I;
    while (K > 0) and TextLess(Items[I], V[K - 1]) do
    begin
      V[K] := V[K - 1];
      Dec(K);
    end;
    V[K] := Items[I];
  end;
  Result := T(V);
end;

{ The records of struct utmpx as they are on this machine. Python wrote them
  on an x86-64, where the session and the time are of 32 bits. }
function NativeUtmp(const Data: string): string;
{$IF defined(CPU64) and not defined(CPUX86_64) and
  not defined(CPUPOWERPC64)}
const
  { from the kind to the exit status }
  HEAD = 336;
  RECORD_SIZE = 384;
var
  At, I: SizeInt;
  Number: Int64;
  Bytes: string[8];
begin
  Result := '';
  SetLength(Bytes, 8);
  At := 1;
  while At < Length(Data) do
  begin
    Result := Result + System.Copy(Data, At, HEAD);
    { session, seconds, microseconds }
    for I := 0 to 2 do
    begin
      Number := PLongInt(@Data[At + HEAD + 4 * I])^;
      System.Move(Number, Bytes[1], 8);
      Result := Result + Bytes;
    end;
    { the address and the unused rest, with 4 bytes to align it }
    Result := Result + System.Copy(Data, At + HEAD + 12, 36) + #0#0#0#0;
    Inc(At, RECORD_SIZE);
  end;
end;
{$ELSE}
begin
  Result := Data;
end;
{$ENDIF}

procedure WriteFile(const Path, Data: string);
var
  S: TFileStream;
begin
  ForceDirectories(ExtractFileDir(Path));
  S := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      S.WriteBuffer(Data[1], Length(Data));
  finally
    S.Free;
  end;
end;

procedure NewFolder;
begin
  if DirectoryExists(Root) then
    Shutil.Rmtree(Root);
  ForceDirectories(Root + '/proc');
  ForceDirectories(Root + '/sys');
  ForceDirectories(Root + '/dev');
end;

function IdsText(const I: TPsIds): string;
begin
  Result := T([N(I.Real), N(I.Effective), N(I.Saved)]);
end;

function MapsText(const M: TPsMemoryMapArray; Grouped: Boolean): string;
var
  V: TStringArray;
  I: Integer;
  Head: string;
begin
  V := nil;
  SetLength(V, Length(M));
  for I := 0 to High(M) do
    with M[I] do
    begin
      Head := Esc(Path) + ',';
      if not Grouped then
        Head := Addr + ',' + Perms + ',' + Head;
      V[I] := '(' + Head + System.Copy(T([N(Rss), N(Size), N(Pss),
        N(SharedClean),
        N(SharedDirty), N(PrivateClean), N(PrivateDirty), N(Referenced),
        N(Anonymous), N(Swap)]), 2, MaxInt);
    end;
  Result := T(V);
end;

function MemoryText(const M: TPsMemory; Full: Boolean): string;
begin
  Result := T([N(M.Rss), N(M.Vms), N(M.Shared), N(M.Text), N(M.Lib),
    N(M.Data), N(M.Dirty)]);
  if Full then
    Result := System.Copy(Result, 1, Length(Result) - 1) + ',' +
      N(M.Uss) + ',' +
      N(M.Pss) + ',' + N(M.Swap) + ')';
end;

function ProcessText(P: TPsProcessPart; const What: string): string;
var
  V: TStringArray;
  I: Integer;
  Threads: TPsThreadArray;
  Files: TPsOpenFileArray;
  Cpus: TIntArray;
  Io: TPsIo;
  C: TPsProcCpuTimes;
  X: TPsCtxSwitches;
begin
  V := nil;
  case What of
    'name': Result := Esc(P.Name);
    'exe': Result := Esc(P.Exe);
    'cwd': Result := Esc(P.Cwd);
    'cmdline':
      begin
        V := P.CmdLine;
        for I := 0 to High(V) do
          V[I] := Esc(V[I]);
        Result := T(V);
      end;
    'environ': Result := EnvironText(P.Environ);
    'terminal': Result := OrNone(P.Terminal);
    'io_counters':
      begin
        Io := P.IoCounters;
        Result := T([N(Io.ReadCount), N(Io.WriteCount), N(Io.ReadBytes),
          N(Io.WriteBytes), N(Io.ReadChars), N(Io.WriteChars)]);
      end;
    'cpu_times':
      begin
        C := P.CpuTimes;
        Result := T([D(C.User), D(C.System), D(C.ChildrenUser),
          D(C.ChildrenSystem), D(C.Iowait)]);
      end;
    'cpu_num': Result := N(P.CpuNum);
    'create_time': Result := D(P.CreateTime);
    'memory_info': Result := MemoryText(P.MemoryInfo, False);
    'memory_full_info': Result := MemoryText(P.MemoryFullInfo, True);
    'maps': Result := MapsText(P.MemoryMaps, False);
    'num_ctx_switches':
      begin
        X := P.NumCtxSwitches;
        Result := T([N(X.Voluntary), N(X.Involuntary)]);
      end;
    'num_threads': Result := N(P.NumThreads);
    'threads':
      begin
        Threads := P.Threads;
        SetLength(V, Length(Threads));
        for I := 0 to High(V) do
          V[I] := T([N(Threads[I].Id), D(Threads[I].UserTime),
            D(Threads[I].SystemTime)]);
        Result := T(V);
      end;
    'status': Result := P.Status;
    'open_files':
      begin
        Files := P.OpenFiles;
        SetLength(V, Length(Files));
        for I := 0 to High(V) do
          V[I] := T([Esc(Files[I].Path), N(Files[I].Fd), N(Files[I].Position),
            Files[I].Mode, N(Files[I].Flags)]);
        Result := SortedText(V);
      end;
    'num_fds': Result := N(P.NumFds);
    'ppid': Result := N(P.Ppid);
    'uids': Result := IdsText(P.Uids);
    'gids': Result := IdsText(P.Gids);
    'eligible_cpus':
      begin
        Cpus := P.EligibleCpus;
        SetLength(V, Length(Cpus));
        for I := 0 to High(V) do
          V[I] := N(Cpus[I]);
        Result := T(V);
      end;
  else
    Result := '?';
  end;
end;

function ConnectionsText(const C: TPsConnectionArray): string;
var
  V: TStringArray;
  I: Integer;

  function Addr(const A: TPsAddr): string;
  begin
    if C[I].Family = AF_UNIX then
      Result := T([Esc(A.Ip)])
    else if A.Port = 0 then
      Result := '()'
    else
      Result := T([A.Ip, N(A.Port)]);
  end;

  function Remote(const A: TPsAddr): string;
  begin
    Result := '()';
    if A.Port <> 0 then
      Result := T([A.Ip, N(A.Port)]);
  end;

  function PidText(P: Int64): string;
  begin
    Result := N(P);
    if P < 0 then
      Result := 'None';
  end;

begin
  V := nil;
  SetLength(V, Length(C));
  for I := 0 to High(C) do
    V[I] := T([N(C[I].Fd), N(C[I].Family), N(C[I].Kind), Addr(C[I].LAddr),
      Remote(C[I].RAddr), C[I].Status, PidText(C[I].Pid)]);
  Result := SortedText(V);
end;

function FreqText(const Q: TPsCpuFreq): string;
begin
  Result := T([D(Q.Current), D(Q.Min), D(Q.Max)]);
end;

function PartitionsText(All: Boolean): string;
var
  P: TPsDiskPartArray;
  V: TStringArray;
  I: Integer;
begin
  P := Computer.DiskPartitions(All);
  V := nil;
  SetLength(V, Length(P));
  for I := 0 to High(P) do
    V[I] := T([Esc(P[I].Device), Esc(P[I].MountPoint), P[I].FsType,
      P[I].Opts]);
  Result := T(V);
end;

{ the counters under their names }
function DiskText(Total: Boolean): string;
var
  A: TPsDiskIoArray;
  One: TPsDiskIo;
  I: Integer;
begin
  A := nil;
  if Total then
  begin
    if not PsUtil.DiskIoTotal(One, False) then
      Exit('None');
    A := TPsDiskIoArray.Create(One);
  end
  else
    A := PsUtil.DiskIoCounters(False);
  Result := '';
  for I := 0 to High(A) do
    with A[I] do
    begin
      if I > 0 then
        Result := Result + ';';
      if not Total then
        Result := Result + Name + '=';
      Result := Result + T([N(ReadCount), N(WriteCount), N(ReadBytes),
        N(WriteBytes), N(ReadTime), N(WriteTime), N(ReadMergedCount),
        N(WriteMergedCount), N(BusyTime)]);
    end;
  if not Total then
    Result := '{' + Result + '}';
end;

function NetText(Total: Boolean): string;
var
  A: TPsNetIoArray;
  One: TPsNetIo;
  I: Integer;
begin
  A := nil;
  if Total then
  begin
    if not PsUtil.NetIoTotal(One, False) then
      Exit('None');
    A := TPsNetIoArray.Create(One);
  end
  else
    A := PsUtil.NetIoCounters(False);
  Result := '';
  for I := 0 to High(A) do
    with A[I] do
    begin
      if I > 0 then
        Result := Result + ';';
      if not Total then
        Result := Result + Name + '=';
      Result := Result + T([N(BytesSent), N(BytesRecv), N(PacketsSent),
        N(PacketsRecv), N(ErrIn), N(ErrOut), N(DropIn), N(DropOut)]);
    end;
  if not Total then
    Result := '{' + Result + '}';
end;

function TemperaturesText(Fahrenheit: Boolean): string;
var
  A: TPsTemperatureArray;
  V: TStringArray;
  I: Integer;

  function Limit(Has: Boolean; const X: Double): string;
  begin
    Result := 'None';
    if Has then
      Result := D(X);
  end;

begin
  A := PsUtil.SensorsTemperatures(Fahrenheit);
  V := nil;
  SetLength(V, Length(A));
  for I := 0 to High(A) do
    V[I] := T([A[I].Chip, A[I].LabelText, D(A[I].Current),
      Limit(A[I].HasHigh, A[I].High), Limit(A[I].HasCritical,
      A[I].Critical)]);
  Result := T(V);
end;

function FolderText: string;
var
  V: TStringArray;
  I: Integer;
  Freq: TPsCpuFreq;
  Freqs: TPsCpuFreqArray;
  Times: TPsCpuTimesArray;
  Stats: TPsCpuStats;
  M: TPsVirtualMemory;
  S: TPsSwapMemory;
  Bat: TPsBattery;
  Fans: TPsFanArray;
  U: TPsUserArray;
  P: TPsProcess;
  Part: TPsProcessPart;
  Map: TPsPidPairArray;
  Numbers: TInt64Array;
  Columns: Integer;
begin
  V := nil;
  Columns := 10;
  if Folder = 'old kernel' then
    Columns := 7;
  case F[0] of
    'cpu_times': Result := LinuxTimes(PsUtil.CpuTimes, Columns);
    'per_cpu_times':
      begin
        Times := PsUtil.PerCpuTimes;
        SetLength(V, Length(Times));
        for I := 0 to High(V) do
          V[I] := LinuxTimes(Times[I], Columns);
        Result := T(V);
      end;
    'cpu_cores':
      begin
        Result := N(PsUtil.CpuCount(False));
        if Result = '0' then
          Result := 'None';
      end;
    'cpu_count':
      begin
        Result := N(PsLinux.CpuCountFromProc);
        if Result = '0' then
          Result := 'None';
      end;
    'cpu_stats':
      begin
        Stats := PsUtil.CpuStats;
        Result := T([N(Stats.CtxSwitches), N(Stats.Interrupts),
          N(Stats.SoftInterrupts), N(Stats.Syscalls)]);
        { None in Python }
        if (Folder = 'old kernel') and (Stats.SoftInterrupts = 0) then
          Result := T([N(Stats.CtxSwitches), N(Stats.Interrupts), 'None',
            '0']);
      end;
    'boot_time': Result := D(PsUtil.BootTime);
    'cpu_freq':
      begin
        Freqs := PsUtil.PerCpuFreq;
        SetLength(V, Length(Freqs));
        for I := 0 to High(V) do
          V[I] := FreqText(Freqs[I]);
        Result := T(V);
      end;
    'cpu_freq_mean':
      if PsUtil.CpuFreq(Freq) then
        Result := FreqText(Freq)
      else
        Result := 'None';
    'virtual_memory':
      begin
        M := PsUtil.VirtualMemory;
        Result := T([N(M.Total), N(M.Available), D(M.Percent), N(M.Used),
          N(M.Free), N(M.Active), N(M.Inactive), N(M.Buffers), N(M.Cached),
          N(M.Shared), N(M.Slab)]);
      end;
    'missing': Result := T(PsUtil.VirtualMemory.Missing);
    'swap_memory':
      begin
        S := PsUtil.SwapMemory;
        Result := T([N(S.Total), N(S.Used), N(S.Free), D(S.Percent), N(S.Sin),
          N(S.Sout)]);
      end;
    'disk_io_all': Result := DiskText(False);
    'disk_io': Result := DiskText(True);
    'net_io_all': Result := NetText(False);
    'net_io': Result := NetText(True);
    'partitions': Result := PartitionsText(False);
    'partitions_all': Result := PartitionsText(True);
    'root_device':
      begin
        Result := OrNone(PsLinux.FindRootDevice(StrToInt(F[1]),
          StrToInt(F[2])));
      end;
    'mode': Result := PsLinux.FileFlagsToMode(StrToInt(F[1]));
    'net': Result := ConnectionsText(PsUtil.NetConnections(F[1]));
    'net_of':
      begin
        Part := Computer.NewProcess(StrToInt(F[1]));
        try
          Result := ConnectionsText(PsLinux.Retrieve(F[2],
            StrToInt(F[1])));
        finally
          Part.Free;
        end;
      end;
    'temperatures': Result := TemperaturesText(False);
    'fahrenheit': Result := TemperaturesText(True);
    'fans':
      begin
        Fans := PsUtil.SensorsFans;
        SetLength(V, Length(Fans));
        for I := 0 to High(V) do
          V[I] := T([Fans[I].Chip, Fans[I].LabelText, N(Fans[I].Current)]);
        Result := T(V);
      end;
    'battery':
      if not PsUtil.SensorsBattery(Bat) then
        Result := 'None'
      else
      begin
        Result := 'None';
        if Bat.HasPowerPlugged then
          Result := B(Bat.PowerPlugged);
        { 77 out of the file capacity is an int }
        if not FileExists(Root + '/sys/class/power_supply/BAT0/energy_full')
          and not
          FileExists(Root + '/sys/class/power_supply/BAT1/charge_full') then
          Result := T([N(Round(Bat.Percent)), N(Bat.SecsLeft), Result])
        else
          Result := T([D(Bat.Percent), N(Bat.SecsLeft), Result]);
      end;
    'users':
      begin
        U := PsUtil.Users;
        SetLength(V, Length(U));
        for I := 0 to High(V) do
          V[I] := T([U[I].Name, OrNone(U[I].Terminal), U[I].Host,
            D(U[I].Started), N(U[I].Pid)]);
        Result := T(V);
      end;
    'of':
      begin
        Part := Computer.NewProcess(StrToInt(F[1]));
        try
          Part.ProcName := 'shown';
          if F[2] = 'open_files' then
            Part.OneshotEnter;
          Result := ProcessText(Part, F[2]);
        finally
          Part.Free;
        end;
      end;
    'full_name', 'grouped':
      begin
        P := TPsProcess.Create(StrToInt(F[1]));
        try
          if F[0] = 'full_name' then
            Result := Esc(P.Name)
          else
            Result := MapsText(P.MemoryMaps, True);
        finally
          P.Free;
        end;
      end;
    'pids':
      begin
        Numbers := PsUtil.Pids;
        SetLength(V, Length(Numbers));
        for I := 0 to High(V) do
          V[I] := N(Numbers[I]);
        Result := T(V);
      end;
    'ppid_map':
      begin
        Map := Computer.PpidMap;
        SetLength(V, Length(Map));
        for I := 0 to High(V) do
          V[I] := T([N(Map[I].Pid), N(Map[I].Ppid)]);
        Result := T(V);
      end;
  else
    Result := '?';
  end;
end;

{ psutil takes the first ')' as the end of the name of a thread and shows
  wrong times then; the last one ends it }
procedure TestThreadName;
var
  Part: TPsProcessPart;
  Threads: TPsThreadArray;
begin
  NewFolder;
  WriteFile(Root + '/proc/70/stat', '70 (a) b (c)) S 1');
  WriteFile(Root + '/proc/70/task/70/stat',
    '70 (a) b (c)) S 1 1 1 0 -1 0 0 0 0 0 250 125 0 0 20 0 1 0 100');
  Part := Computer.NewProcess(70);
  try
    Threads := Part.Threads;
    CheckInt(1, Length(Threads), 'a ")" in the name: threads');
    CheckNear(250 / 100, Threads[0].UserTime,
      'a ")" in the name: user time');
    CheckNear(125 / 100, Threads[0].SystemTime,
      'a ")" in the name: system time');
  finally
    Part.Free;
  end;
end;
{$ENDIF}

procedure TestGoldens;
var
  Row, Got: string;
  Wrap: TPsWrapNumbers;
begin
  Wrap := TPsWrapNumbers.Create;
  Root := '';
  {$IFDEF LINUX}
  Root := ExcludeTrailingPathDelimiter(GetTempDir) + '/psutiltest_' +
    IntToStr(GetProcessID);
  PsLinux.ProcRoot := Root + '/proc';
  PsLinux.SysRoot := Root + '/sys';
  PsLinux.DevRoot := Root + '/dev';
  PsLinux.UtmpPath := Root + '/proc/utmp';
  {$ENDIF}
  try
    for Row in PsRows do
    begin
      SplitTabs(Row);
      case F[0] of
        'wrap_new': Wrap.CacheClear;
        'wrap':
          CheckStr(F[2],
            CountersText(Wrap.Run(ToCounters(F[1]))), 'wrap_numbers ' + F[1]);
        { the times are not the same on the two systems }
        {$IFDEF WINDOWS}'percent'{$ELSE}'percent_win'{$ENDIF}: ;
        {$IFDEF WINDOWS}'percent_win'{$ELSE}'percent'{$ENDIF},
        'usage_percent', 'environ', 'exception', 'dos_path':
          CheckStr(F[High(F)], PlainText, System.Copy(Row, 1, 70));
        'folder':
          begin
            Folder := F[1];
            {$IFDEF LINUX}
            NewFolder;
            {$ENDIF}
          end;
        {$IFDEF LINUX}
        'file':
          if F[1] = 'proc/utmp' then
            WriteFile(Root + '/' + F[1], NativeUtmp(Unesc(F[2])))
          else
            WriteFile(Root + '/' + F[1], Unesc(F[2]));
        'dir': ForceDirectories(Root + '/' + F[1]);
        'link':
          begin
            ForceDirectories(ExtractFileDir(Root + '/' + F[1]));
            Os.OsSymlink(StringReplace(F[2], '@', Root, []),
              Root + '/' + F[1]);
          end;
        'drop':
          if DirectoryExists(Root + '/' + F[1]) then
            Shutil.Rmtree(Root + '/' + F[1])
          else
            DeleteFile(Root + '/' + F[1]);
      else
        try
          Got := FolderText;
        except
          on E: Exception do
            Got := ErrorText(E);
        end;
        CheckStr(F[High(F)], Got, Folder + ': ' + System.Copy(Row, 1, 50));
        {$ENDIF}
      end;
    end;
    {$IFDEF LINUX}
    TestThreadName;
    {$ENDIF}
  finally
    Wrap.Free;
    {$IFDEF LINUX}
    Shutil.Rmtree(Root);
    PsLinux.ProcRoot := '/proc';
    PsLinux.SysRoot := '/sys';
    PsLinux.DevRoot := '/dev';
    PsLinux.UtmpPath := '';
    {$ENDIF}
    Root := '';
  end;
end;

{ ---- this computer ---- }

{ Wine has not all of the performance counters of Windows }
function OnWine: Boolean;
begin
  {$IFDEF WINDOWS}
  Result := GetProcAddress(GetModuleHandle('ntdll.dll'),
    'wine_get_version') <> nil;
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure TestComputer;
var
  M: TPsVirtualMemory;
  S: TPsSwapMemory;
  C, C2: TPsCpuTimes;
  X: Double;
  All: TPsCpuTimesArray;
  U: TPsDiskUsage;
  Parts: TPsDiskPartArray;
  Addrs: TPsNicAddrArray;
  Nics: TPsNicStatsArray;
  I: Integer;
  Found: Boolean;
  L1, L5, L15: Double;
  Bat: TPsBattery;
  Load: TDoubleArray;
begin
  M := PsUtil.VirtualMemory;
  Check((M.Total > 1000000) and (M.Available > 0) and
    (M.Used = M.Total - M.Available) and (M.Available <= M.Total), 'memory');
  CheckNear(M.Used / M.Total * 100, M.Percent, 'memory percent', 0.051);
  try
    S := PsUtil.SwapMemory;
  except
    on E: EPyRuntimeError do
    begin
      if not OnWine then
        raise;
      S := Default(TPsSwapMemory);
    end;
  end;
  Check((S.Total >= 0) and (S.Used + S.Free = S.Total) and
    (S.Percent >= 0) and (S.Percent <= 100), 'swap');
  Check(PsUtil.CpuCount >= 1, 'cpu_count');
  Check(PsUtil.CpuCount(False) >= 0, 'cpu_count of the cores');
  C := PsUtil.CpuTimes;
  Check((C.User >= 0) and (C.Sum > 0), 'cpu_times');
  All := PsUtil.PerCpuTimes;
  Check(Length(All) >= 1, 'per cpu times');
  C2 := PsUtil.CpuTimes;
  Check(C2.Sum >= C.Sum, 'cpu_times rise');
  X := PsUtil.CpuPercent(0.05);
  Check((X >= 0) and (X <= 100), 'cpu_percent');
  X := PsUtil.CpuPercent;
  Check((X >= 0) and (X <= 100), 'cpu_percent since the last call');
  Load := PsUtil.PerCpuPercent(0.05);
  CheckInt(Length(All), Length(Load), 'cpu_percent of each');
  CheckInt(Length(All),
    Length(PsUtil.PerCpuTimesPercent), 'cpu_times_percent of each');
  C := PsUtil.CpuTimesPercent(0.05);
  Check((C.Idle >= 0) and (C.Idle <= 100), 'cpu_times_percent');
  Check(PsUtil.CpuStats.CtxSwitches >= 0, 'cpu_stats');
  L1 := 0;
  L5 := 0;
  L15 := 0;
  try
    PsUtil.GetLoadAvg(L1, L5, L15);
  except
    on E: EPyRuntimeError do
      if not OnWine then
        raise;
  end;
  Check((L1 >= 0) and (L5 >= 0) and (L15 >= 0), 'getloadavg');
  U := PsUtil.DiskUsage(GetCurrentDir);
  Check((U.Total > 0) and (U.Used >= 0) and (U.Free >= 0) and
    (U.Used <= U.Total) and (U.Percent >= 0) and (U.Percent <= 100),
    'disk_usage');
  try
    PsUtil.DiskUsage(GetCurrentDir + '/no such file');
    Check(False, 'disk_usage of nothing');
  except
    on E: EPyOSError do
      Check(True, 'disk_usage of nothing');
  end;
  Parts := PsUtil.DiskPartitions(True);
  Check(Length(Parts) >= 1, 'disk_partitions');
  Check(Length(PsUtil.DiskIoCounters) >= 0, 'disk_io_counters');
  PsUtil.DiskIoCacheClear;
  Check(Length(PsUtil.NetIoCounters) >= 0, 'net_io_counters');
  PsUtil.NetIoCacheClear;
  Addrs := PsUtil.NetIfAddrs;
  Found := False;
  for I := 0 to High(Addrs) do
    if Addrs[I].Address = '127.0.0.1' then
    begin
      Found := True;
      CheckStr('255.0.0.0', Addrs[I].Netmask, 'netmask');
      CheckInt(PsTypes.AF_INET, Addrs[I].Family, 'family');
    end;
  Check(Found, 'net_if_addrs');
  Nics := PsUtil.NetIfStats;
  Check(Length(Nics) >= 1, 'net_if_stats');
  {$IFDEF LINUX}
  for I := 0 to High(Nics) do
    if Nics[I].Name = 'lo' then
    begin
      Check(Nics[I].IsUp, 'lo is up');
      CheckStr('up,loopback,running', Nics[I].Flags, 'flags of lo');
      Check(Nics[I].Mtu >= 1500, 'mtu of lo');
    end;
  {$ENDIF}
  X := PsUtil.BootTime;
  Check((X > 1.0e9) and (X <= TimeX.PyTime + 5), 'boot_time');
  try
    Check(Length(PsUtil.Users) >= 0, 'users');
  except
    { Wine does not know from where a user comes }
    on E: EPyOSError do
      if not OnWine then
        raise;
  end;
  try
    PsUtil.SensorsBattery(Bat);
    Check(True, 'sensors_battery');
  except
    { no folder for power supplies }
    on E: EPyFileNotFoundError do
      Check(True, 'sensors_battery');
  end;
  Check(PsUtil.PidExists(GetProcessID), 'pid_exists');
  Check(not PsUtil.PidExists(-1), 'pid_exists of nothing');
  Check(not PsUtil.PidExists(99999999999), 'pid_exists of a high number');
  try
    PsUtil.NetConnections('ip');
    Check(False, 'kind of a connection');
  except
    on E: EPyValueError do
      CheckStr('invalid kind argument ''ip''; ' +
        'valid ones are: (''all'', ''tcp'', ''tcp4'', ''udp'', ''udp4'', ' +
        '''inet'', ''inet4'', ''inet6'', ''tcp6'', ''udp6'', ''unix'')',
        E.Message, 'kind of a connection');
  end;
  try
    PsUtil.CpuPercent(-1);
    Check(False, 'negative interval');
  except
    on E: EPyValueError do
      CheckStr('interval is not positive (got -1.0)',
        E.Message, 'negative interval');
  end;
end;

{ ---- this process ---- }

function SameFile(const A, B: string): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := SameText(ExtractFileName(A), ExtractFileName(B));
  {$ELSE}
  Result := A = B;
  {$ENDIF}
end;

procedure TestMyself;
var
  P, Up: TPsProcess;
  M, Full: TPsMemory;
  Env: TPsEnviron;
  Files: TPsOpenFileArray;
  Conns: TPsConnectionArray;
  Threads: TPsThreadArray;
  Cpus: TIntArray;
  Path: string;
  S: TFileStream;
  I, Count: Integer;
  Found: Boolean;
  X, Until_: Double;
  Listener: TPySocket;
  Addr: TSockAddress;
begin
  P := TPsProcess.Create;
  try
    CheckInt64(GetProcessID, P.Pid, 'pid');
    CheckStr(ExtractFileName(ParamStr(0)), P.Name, 'name');
    Check(SameFile(P.Exe, ExpandFileName(ParamStr(0))), 'exe');
    Check((Length(P.CmdLine) = ParamCount + 1) and
      SameFile(ExtractFileName(P.CmdLine[0]), ExtractFileName(ParamStr(0))),
      'cmdline');
    CheckStr(STATUS_RUNNING, P.Status, 'status');
    Check(P.Username <> '', 'username');
    Check((P.CreateTime <= TimeX.PyTime + 2) and
      (P.CreateTime > TimeX.PyTime - 3600), 'create_time');
    CheckStr(ExcludeTrailingPathDelimiter(GetCurrentDir),
      ExcludeTrailingPathDelimiter(P.Cwd), 'cwd');
    Env := P.Environ;
    Found := False;
    for I := 0 to High(Env) do
      if (Env[I].Name = 'PATH') and
        (Env[I].Value = SysUtils.GetEnvironmentVariable('PATH')) then
        Found := True;
    Check(Found, 'environ');
    Check(P.IsRunning, 'is_running');
    M := P.MemoryInfo;
    Check((M.Rss > 100000) and (M.Vms > 100000), 'memory_info');
    try
      Full := P.MemoryFullInfo;
    except
      { Wine does not list the pages }
      on E: EPyOSError do
      begin
        if not OnWine then
          raise;
        Full := M;
        Full.Uss := M.Rss;
      end;
    end;
    Check((Full.Uss > 0) and (Full.Uss < 1 shl 40), 'memory_full_info');
    X := P.MemoryPercent;
    Check((X > 0) and (X < 100), 'memory_percent');
    if not OnWine then
      Check(P.MemoryPercent('uss') > 0, 'memory_percent uss');
    try
      P.MemoryPercent('all');
      Check(False, 'memory_percent all');
    except
      on E: EPyValueError do
        Check(Pos('invalid memtype ''all''; valid types are (''rss'', ''vms''',
          E.Message) = 1, 'memory_percent all');
    end;
    Check(Length(P.MemoryMaps) >= 1, 'memory_maps');
    Check(Length(P.MemoryMaps(False)) >=
      Length(P.MemoryMaps), 'memory_maps of each');
    Check(P.NumThreads >= 1, 'num_threads');
    Threads := P.Threads;
    Check((Length(Threads) >= 1) and (Threads[0].Id > 0), 'threads');
    Check(P.NumCtxSwitches.Voluntary >= 0, 'num_ctx_switches');
    Check(P.IoCounters.ReadCount >= 0, 'io_counters');
    { two calls while the program is busy }
    CheckStr('0.0', D(P.CpuPercent), 'cpu_percent the first time');
    Until_ := TimeX.Monotonic + 0.2;
    Count := 0;
    repeat
      Inc(Count);
    until TimeX.Monotonic > Until_;
    X := P.CpuPercent;
    Check((X > 5) and (X <= 100.0 * 64), 'cpu_percent of a busy process');
    Check(P.CpuTimes.User + P.CpuTimes.System > 0.03, 'cpu_times');
    P.OneshotEnter;
    P.OneshotEnter;
    CheckInt64(P.Ppid, P.Ppid, 'ppid in oneshot');
    Check(P.MemoryInfo.Rss = P.MemoryInfo.Rss, 'memory in oneshot');
    P.OneshotExit;
    P.OneshotExit;
    Cpus := P.CpuAffinity;
    Check(Length(Cpus) >= 1, 'cpu_affinity');
    P.CpuAffinity([Cpus[High(Cpus)]]);
    CheckInt(1, Length(P.CpuAffinity), 'cpu_affinity of one');
    CheckInt(Cpus[High(Cpus)], P.CpuAffinity[0], 'cpu_affinity is set');
    P.CpuAffinity(Cpus);
    CheckInt(Length(Cpus), Length(P.CpuAffinity), 'cpu_affinity of all');
    try
      P.CpuAffinity([60000]);
      Check(False, 'cpu_affinity of a wrong number');
    except
      on E: EPyValueError do
        Check(Pos('invalid CPU 60000', E.Message) = 1,
          'cpu_affinity of a wrong number');
    end;
    { an open file }
    Path := IncludeTrailingPathDelimiter(GetTempDir) + 'psutil_open_' +
      IntToStr(GetProcessID) + '.txt';
    S := TFileStream.Create(Path, fmCreate);
    try
      S.WriteBuffer(Path[1], 5);
      Files := P.OpenFiles;
      Found := False;
      for I := 0 to High(Files) do
        if SameFile(Files[I].Path, Path) then
        begin
          Found := True;
          {$IFDEF LINUX}
          CheckInt64(5, Files[I].Position, 'position');
          CheckInt(S.Handle, Files[I].Fd, 'fd');
          CheckStr('r+', Files[I].Mode, 'mode');
          {$ENDIF}
        end;
      Check(Found, 'open_files');
    finally
      S.Free;
    end;
    DeleteFile(Path);
    { a connection }
    Listener := TPySocket.Create(SocketX.AF_INET, SocketX.SOCK_STREAM);
    try
      Listener.Bind(SocketX.InetAddr('127.0.0.1', 0));
      Listener.Listen(1);
      Addr := Listener.GetSockName;
      Found := False;
      { Wine does not know whose connections they are }
      if OnWine then
        Conns := PsUtil.NetConnections('tcp4')
      else
        Conns := P.NetConnections('tcp4');
      for I := 0 to High(Conns) do
        if (Conns[I].LAddr.Port = Addr.Port) and
          (Conns[I].LAddr.Ip = '127.0.0.1') and
          (Conns[I].Status = CONN_LISTEN) then
          Found := True;
      Check(Found, 'net_connections');
      Found := False;
      Conns := PsUtil.NetConnections;
      for I := 0 to High(Conns) do
        if (Conns[I].LAddr.Port = Addr.Port) and
          ((Conns[I].Pid = P.Pid) or OnWine) then
          Found := True;
      Check(Found, 'net_connections of all');
    finally
      Listener.Free;
    end;
    { the text and the parent }
    Path := P.ToString;
    Check((Pos('psutil.Process(pid=' + IntToStr(P.Pid) +
      ', name=''', Path) = 1) and (Pos('status=''running'', started=''',
      Path) > 0), 'str ' + Path);
    Up := P.Parent;
    if Up <> nil then
      CheckInt64(P.Ppid, Up.Pid, 'parent');
    Up.Free;
    P.Parents.Free;
    Up := TPsProcess.Create(P.Pid);
    Check(P.Same(Up), 'two objects of one process');
    Up.Free;
    {$IFDEF LINUX}
    CheckInt64(FpGetUid, P.Uids.Real, 'uids');
    CheckInt64(FpGetGid, P.Gids.Real, 'gids');
    Check(P.NumFds >= 1, 'num_fds');
    Check(P.CpuNum >= 0, 'cpu_num');
    Check((P.Terminal = '') or (Pos('/dev/', P.Terminal) = 1), 'terminal');
    try
      P.NumHandles;
      Check(False, 'num_handles');
    except
      on E: EPyNotImplementedError do
        CheckStr('psutil: NumHandles is not available on ' +
          'this system', E.Message, 'num_handles');
    end;
    {$ENDIF}
    {$IFDEF WINDOWS}
    Check((P.NumHandles >= 1) or OnWine, 'num_handles');
    try
      P.NumFds;
      Check(False, 'num_fds');
    except
      on E: EPyNotImplementedError do
        Check(True, 'num_fds');
    end;
    {$ENDIF}
  finally
    P.Free;
  end;
end;

{ ---- children ---- }

{ this program again, which only waits or ends }
function StartChild(const What: string): Subprocess.TPopen;
begin
  Result := Subprocess.TPopen.Create([ExpandFileName(ParamStr(0)), What]);
end;

procedure RunAsChild(const What: string);
begin
  if System.Copy(What, 1, 4) = 'exit' then
    Halt(StrToInt(System.Copy(What, 5, 9)));
  TimeX.PySleep(60);
  Halt(0);
end;

procedure TestChildren;
var
  Child, Child2: Subprocess.TPopen;
  P, Q, Me: TPsProcess;
  List, Gone, Alive: TPsProcessList;
  Iter: TPsProcessIter;
  Code: Int64;
  I, K: Integer;
  Counter: TGoneCounter;
  Kept: TPsProcess;
  {$IFDEF LINUX}
  Soft, Hard: Int64;
  Nice: TPsIoNice;
  {$ENDIF}
  {$IFDEF WINDOWS}
  Priority: Integer;
  {$ENDIF}
begin
  Child := StartChild('sleep');
  P := TPsProcess.Create(Child.Pid);
  Me := TPsProcess.Create;
  try
    Check(P.IsRunning and PsUtil.PidExists(P.Pid), 'a child is running');
    CheckInt64(Me.Pid, P.Ppid, 'ppid of a child');
    Q := P.Parent;
    Check(Q.Same(Me), 'parent of a child');
    Q.Free;
    List := P.Parents;
    Check((List.Count >= 1) and List[0].Same(Me), 'parents');
    List.Free;
    List := Me.Children;
    K := 0;
    for I := 0 to List.Count - 1 do
      if List[I].Same(P) then
        Inc(K);
    List.Free;
    CheckInt(1, K, 'children');
    List := Me.Children(True);
    K := 0;
    for I := 0 to List.Count - 1 do
      if List[I].Same(P) then
        Inc(K);
    List.Free;
    CheckInt(1, K, 'children of the children');
    try
      P.Wait(Code, 0.05);
      Check(False, 'timeout');
    except
      on E: EPsTimeoutExpired do
        CheckStr('timeout after 0.05 seconds (pid=' +
          IntToStr(P.Pid) + ')', E.Message, 'timeout');
    end;
    try
      P.Wait(Code, -2);
      Check(False, 'negative timeout');
    except
      on E: EPyValueError do
        CheckStr('timeout must be positive or zero (got -2.0)', E.Message,
          'negative timeout');
    end;
    { priorities }
    {$IFDEF LINUX}
    P.Nice(7);
    CheckInt(7, P.Nice, 'nice');
    P.IoNice(IOPRIO_CLASS_BE, 5);
    Nice := P.IoNice;
    CheckInt(IOPRIO_CLASS_BE, Nice.IoClass, 'ionice class');
    CheckInt(5, Nice.Value, 'ionice value');
    P.IoNice(IOPRIO_CLASS_IDLE);
    CheckInt(IOPRIO_CLASS_IDLE, P.IoNice.IoClass, 'ionice idle');
    try
      P.IoNice(IOPRIO_CLASS_IDLE, 3);
      Check(False, 'ionice idle with a value');
    except
      on E: EPyValueError do
        CheckStr('<IOPriority.IOPRIO_CLASS_IDLE: 3> ioclass accepts no value',
          E.Message, 'ionice idle with a value');
    end;
    try
      P.IoNice(IOPRIO_CLASS_BE, 8);
      Check(False, 'ionice 8');
    except
      on E: EPyValueError do
        CheckStr('value not in 0-7 range', E.Message, 'ionice 8');
    end;
    P.RLimit(RLIMIT_NOFILE, Soft, Hard);
    P.SetRLimit(RLIMIT_NOFILE, 100, Hard);
    P.RLimit(RLIMIT_NOFILE, Soft, Hard);
    CheckInt64(100, Soft, 'rlimit');
    try
      P.SetRLimit(RLIMIT_CORE, 10, 5);
      Check(False, 'rlimit above its maximum');
    except
      on E: EPyValueError do
        CheckStr('current limit exceeds maximum limit', E.Message,
          'rlimit above its maximum');
    end;
    {$ENDIF}
    {$IFDEF WINDOWS}
    { a new process has a low priority of its parent, but not a high one }
    Priority := Me.Nice;
    if (Priority <> IDLE_PRIORITY_CLASS) and
      (Priority <> BELOW_NORMAL_PRIORITY_CLASS) then
      Priority := NORMAL_PRIORITY_CLASS;
    CheckInt(Priority, P.Nice, 'nice');
    P.Nice(NORMAL_PRIORITY_CLASS);
    CheckInt(NORMAL_PRIORITY_CLASS, P.Nice, 'nice is normal');
    P.Nice(BELOW_NORMAL_PRIORITY_CLASS);
    CheckInt(BELOW_NORMAL_PRIORITY_CLASS, P.Nice, 'nice is set');
    {$ENDIF}
    { stop and go }
    {$IFDEF LINUX}
    P.Suspend;
    I := 0;
    while (P.Status <> STATUS_STOPPED) and (I < 200) do
    begin
      TimeX.PySleep(0.01);
      Inc(I);
    end;
    CheckStr(STATUS_STOPPED, P.Status, 'suspend');
    P.Resume;
    I := 0;
    while (P.Status = STATUS_STOPPED) and (I < 200) do
    begin
      TimeX.PySleep(0.01);
      Inc(I);
    end;
    Check(P.Status <> STATUS_STOPPED, 'resume');
    {$ENDIF}
    { it is in the list of all, and the object stays the same }
    Iter := TPsProcessIter.Create;
    Iter.Refresh;
    Kept := nil;
    for I := 0 to Iter.Items.Count - 1 do
      if Iter.Items[I].Same(P) then
        Kept := Iter.Items[I];
    Check(Kept <> nil, 'process_iter');
    Iter.Refresh;
    K := 0;
    for I := 0 to Iter.Items.Count - 1 do
      if Iter.Items[I] = Kept then
        Inc(K);
    CheckInt(1, K, 'process_iter keeps its objects');
    { and gone }
    P.Kill;
    {$IFDEF LINUX}
    I := 0;
    while (P.Status <> STATUS_ZOMBIE) and (I < 200) do
    begin
      TimeX.PySleep(0.01);
      Inc(I);
    end;
    CheckStr(STATUS_ZOMBIE, P.Status, 'status of a zombie');
    Check(P.IsRunning, 'a zombie is running');
    try
      P.Exe;
      Check(False, 'exe of a zombie');
    except
      on E: EPsZombieProcess do
        Check(E.Pid = P.Pid, 'exe of a zombie');
    end;
    {$ENDIF}
    Check(P.Wait(Code, 20), 'wait');
    {$IFDEF UNIX}
    CheckInt64(-9, Code, 'the signal');
    {$ELSE}
    CheckInt64(15, Code, 'the exit code');
    {$ENDIF}
    Check(P.Wait(Code), 'wait again');
    Check(not P.IsRunning, 'it is gone');
    Iter.Refresh;
    K := 0;
    for I := 0 to Iter.Items.Count - 1 do
      if Iter.Items[I].Pid = P.Pid then
        Inc(K);
    CheckInt(0, K, 'process_iter without it');
    Iter.Free;
    try
      P.MemoryInfo;
      Check(False, 'memory of nothing');
    except
      on E: EPsNoSuchProcess do
        Check(Pos('process no longer exists (pid=' +
          IntToStr(P.Pid), E.Message) = 1, 'memory of nothing');
    end;
    try
      TPsProcess.Create(P.Pid).Free;
      Check(False, 'a process that is gone');
    except
      on E: EPsNoSuchProcess do
        CheckStr('process PID not found (pid=' +
          IntToStr(P.Pid) + ')', E.Message, 'a process that is gone');
    end;
    Check(Pos('status=''terminated'', exitcode=',
      P.ToString) > 0, 'str of nothing');
  finally
    P.Free;
    Me.Free;
    Child.Free;
  end;

  { two at once }
  Child := StartChild('exit7');
  Child2 := StartChild('sleep');
  List := TPsProcessList.Create(True);
  Counter := TGoneCounter.Create;
  Alive := nil;
  Gone := nil;
  try
    { it may have ended already, but as a child it is still there }
    try
      List.Add(TPsProcess.Create(Child.Pid));
    except
      on E: EPsNoSuchProcess do ;
    end;
    List.Add(TPsProcess.Create(Child2.Pid));
    PsUtil.WaitProcs(List, 1.5, Gone, Alive, @Counter.Gone);
    CheckInt(List.Count - 1, Gone.Count, 'wait_procs: gone');
    CheckInt(1, Alive.Count, 'wait_procs: alive');
    CheckInt(Gone.Count, Counter.Count, 'wait_procs: callback');
    if Gone.Count = 1 then
      CheckInt64(7, Gone[0].ExitCode, 'wait_procs: exit code');
    Alive[0].Terminate;
    FreeAndNil(Gone);
    FreeAndNil(Alive);
    PsUtil.WaitProcs(List, 20, Gone, Alive);
    CheckInt(0, Alive.Count, 'wait_procs: all gone');
    {$IFDEF UNIX}
    CheckInt64(-15, Gone[Gone.Count - 1].ExitCode, 'wait_procs: SIGTERM');
    {$ENDIF}
  finally
    Gone.Free;
    Alive.Free;
    Counter.Free;
    List.Free;
    Child.Free;
    Child2.Free;
  end;

  try
    TPsProcess.Create(-5).Free;
    Check(False, 'a negative pid');
  except
    on E: EPyValueError do
      CheckStr('pid must be a positive integer (got -5)',
        E.Message, 'a negative pid');
  end;
  try
    TPsProcess.Create(99999999999).Free;
    Check(False, 'a pid that is too high');
  except
    on E: EPsNoSuchProcess do
      CheckStr('process PID out of range (pid=99999999999)', E.Message,
        'a pid that is too high');
  end;
end;

{$IFDEF WINDOWS}
procedure TestServices;
var
  All: TWinServiceArray;
  I: Integer;
  One: TWinService;
begin
  All := PsWindows.WinServiceIter;
  Check(Length(All) >= 1, 'win_service_iter');
  for I := 0 to High(All) do
    if I < 5 then
    begin
      One := PsWindows.WinServiceGet(All[I].Name);
      CheckStr(All[I].Name, One.Name, 'service name');
      CheckStr(All[I].DisplayName, One.DisplayName, 'service display name');
    end;
  try
    PsWindows.WinServiceGet('no such service');
    Check(False, 'no service');
  except
    on E: EPsNoSuchProcess do
      CheckStr('service ''no such service'' does not exist ' +
        '(name=''no such service'')', E.Message, 'no service');
  end;
end;
{$ENDIF}

begin
  if ParamCount = 1 then
    RunAsChild(ParamStr(1));
  TestGoldens;
  TestComputer;
  TestMyself;
  TestChildren;
  {$IFDEF WINDOWS}
  TestServices;
  {$ENDIF}
  Halt(TestFinish);
end.
