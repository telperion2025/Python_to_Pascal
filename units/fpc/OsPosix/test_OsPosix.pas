program test_OsPosix;

{ Console test runner for OsPosix. The steps and their answers are in
  os_posix_goldens.inc, which src/osposix_goldens.py writes from real CPython
  3.12.13; the verbs are described there. What depends on the machine is
  compared with another way to ask the system. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, StringX, Os, OsPosix, Shutil,
  Tempfile, TestKit;

{$IFDEF UNIX}

{$I os_posix_goldens.inc}

const
  { a number that no file has }
  BadFd = 9999;
  C_TIOCSWINSZ = $5414;
  C_ENOTSUP = 95;

function c_ioctl(Fd: Integer; Request: PtrUInt; Arg: Pointer): Integer;
  cdecl; external 'c' name 'ioctl';

var
  { the open files by their letter; -1 is none }
  Fds: array[AnsiChar] of Integer;
  WalkErrors: string;

type
  TErrorSink = class
    procedure OnError(E: EPyOSError);
  end;

procedure TErrorSink.OnError(E: EPyOSError);
begin
  WalkErrors := WalkErrors + ' ' + E.Message;
end;

var
  Sink: TErrorSink;

function Split(const S: string; C: Char): TStringArray;
var
  Start, I: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = C) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := System.Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function Join(const A: array of string; const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

function Sorted(const A: TStringArray): TStringArray;
var
  I, J: Integer;
  T: string;
begin
  Result := System.Copy(A);
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Result[J], T) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

function SortedList(L: TStringList): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, L.Count);
  for I := 0 to L.Count - 1 do
    Result[I] := L[I];
  Result := Sorted(Result);
end;

function OctToInt(const S: string): Integer;
var
  C: Char;
begin
  Result := 0;
  for C in S do
    Result := Result * 8 + Ord(C) - Ord('0');
end;

function OctOf(V: Int64): string;
begin
  Result := '';
  repeat
    Result := Chr(Ord('0') + V mod 8) + Result;
    V := V div 8;
  until V = 0;
end;

function B(Value: Boolean): string;
begin
  if Value then
    Result := '1'
  else
    Result := '0';
end;

function BytesOf(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    System.Move(S[1], Result[0], Length(S));
end;

function Times(const S: string; N: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to N do
    Result := Result + S;
end;

function TextOf(const A: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(A));
  if A <> nil then
    System.Move(A[0], Result[1], Length(A));
end;

function FdOf(const Name: string): Integer;
begin
  if Name = '!' then
    Exit(BadFd);
  Result := Fds[Name[1]];
end;

function At(const Name: string): Integer;
begin
  if Name = '.' then
    Exit(OsPosix.AT_FDCWD);
  Result := FdOf(Name);
end;

procedure SetFd(const Name: string; Fd: Integer);
begin
  { the former one is lost in the Python session too }
  Fds[Name[1]] := Fd;
end;

function StatText(const St: TOsStatResult): string;
begin
  Result := OctOf(St.st_mode);
  if (St.st_mode and $F000) <> $4000 then
    Result := Result + ' ' + IntToStr(St.st_size) + ' ' +
      IntToStr(St.st_nlink);
end;

{ a list with '~' between its items; '' is no item }
function Items(const S: string): TStringArray;
begin
  Result := nil;
  if S <> '' then
    Result := Split(S, '~');
end;

function IntsOf(const S: string): TIntArray;
var
  Parts: TStringArray;
  I: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Parts := Split(S, ',');
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
    Result[I] := StrToInt(Parts[I]);
end;

function ActionOf(const Text: string): TSpawnFileAction;
var
  P: TStringArray;
  Flags: Integer;
begin
  P := Split(Text, ',');
  case P[0] of
    'open':
      begin
        Flags := Os.O_RDONLY;
        if P[3] = 'w' then
          Flags := Os.O_WRONLY or Os.O_CREAT or Os.O_TRUNC;
        Result := OsPosix.SpawnOpen(StrToInt(P[1]), P[2], Flags,
          OctToInt(P[4]));
      end;
    'close': Result := OsPosix.SpawnClose(StrToInt(P[1]));
    'dup2':
      Result := OsPosix.SpawnDup2(StrToInt(P[1]), StrToInt(P[2]));
  else
    Result := OsPosix.SpawnClose(0);
    Result.Kind := 7;
  end;
end;

function OptionsOf(const Actions, Text: string): TSpawnOptions;
var
  List, Pair, Two: TStringArray;
  I: Integer;
begin
  Result := OsPosix.SpawnOptions;
  List := Items(Actions);
  SetLength(Result.FileActions, Length(List));
  for I := 0 to High(List) do
    Result.FileActions[I] := ActionOf(List[I]);
  List := Items(Text);
  for I := 0 to High(List) do
  begin
    Pair := Split(List[I], '=');
    case Pair[0] of
      'resetids': Result.ResetIds := Pair[1] = '1';
      'setsid': Result.SetSid := Pair[1] = '1';
      'setpgroup':
        begin
          Result.HasSetPGroup := True;
          Result.SetPGroup := StrToInt(Pair[1]);
        end;
      'scheduler':
        begin
          Two := Split(Pair[1], ',');
          Result.HasScheduler := True;
          Result.HasSchedPolicy := Two[0] <> 'None';
          if Result.HasSchedPolicy then
            Result.SchedPolicy := StrToInt(Two[0]);
          Result.SchedPriority := StrToInt(Two[1]);
        end;
      'setsigmask':
        begin
          Result.HasSetSigMask := True;
          Result.SetSigMask := IntsOf(Pair[1]);
        end;
      'setsigdef':
        begin
          Result.HasSetSigDef := True;
          Result.SetSigDef := IntsOf(Pair[1]);
        end;
    end;
  end;
end;

{ spawn|function|path|arguments|environment|file actions|options }
function SpawnText(const A: TStringArray): string;
var
  Args, Env, Keys, Values: TStringArray;
  Options: TSpawnOptions;
  I, Pid, Status: Integer;
begin
  Args := Items(A[3]);
  for I := 0 to High(Args) do
    if Args[I] = '<empty>' then
      Args[I] := '';
  Env := Items(A[4]);
  Keys := nil;
  Values := nil;
  SetLength(Keys, Length(Env));
  SetLength(Values, Length(Env));
  for I := 0 to High(Env) do
  begin
    Keys[I] := System.Copy(Env[I], 1, Pos(':', Env[I]) - 1);
    Values[I] := System.Copy(Env[I], Pos(':', Env[I]) + 1, MaxInt);
  end;
  Options := OptionsOf(A[5], A[6]);
  if A[1] = 'posix_spawnp' then
    Pid := OsPosix.PosixSpawnP(A[2], Args, Keys, Values, Options)
  else if (A[5] = '') and (A[6] = '') then
    Pid := OsPosix.PosixSpawn(A[2], Args, Keys, Values)
  else
    Pid := OsPosix.PosixSpawn(A[2], Args, Keys, Values, Options);
  Result := 'group' + B(OsPosix.GetPGid(Pid) = Pid) + ' sid' +
    B(OsPosix.GetSid(Pid) = Pid);
  Os.OsWaitpid(Pid, 0, Status);
  Result := Result + ' exit' + IntToStr(Os.OsWaitstatusToExitcode(Status));
end;

function ScanText(Fd: Integer): string;
var
  Entries: TOsDirEntryArray;
  Rows: TStringArray;
  I: Integer;
begin
  Entries := OsPosix.ScandirFd(Fd);
  Rows := nil;
  SetLength(Rows, Length(Entries));
  for I := 0 to High(Entries) do
    Rows[I] := Entries[I].Path + ':' +
      B(OsPosix.EntryIsDirAt(Fd, Entries[I])) +
      B(OsPosix.EntryIsFileAt(Fd, Entries[I])) +
      B(OsPosix.EntryIsSymlinkAt(Fd, Entries[I])) +
      B(OsPosix.EntryIsDirAt(Fd, Entries[I], False)) +
      B(OsPosix.EntryIsFileAt(Fd, Entries[I], False)) + ':' +
      OctOf(OsPosix.EntryStatAt(Fd, Entries[I], False).st_mode and $F000);
  Result := Join(Sorted(Rows), ' ');
end;

function WalkText(const Top, Dir: string; TopDown, Follow: Boolean;
  const Prune: string): string;
var
  Walk: TFwalk;
  Path, Name: string;
  Dirs, Files: TStringList;
  Fd, I: Integer;
  Size: Int64;
  Here, There: TOsStatResult;
  Rows, Gone, Kept: TStringArray;
  Drop: Boolean;
begin
  WalkErrors := '';
  Gone := Split(Prune, ',');
  Rows := nil;
  Walk := TFwalk.Create(Top, TopDown, @Sink.OnError, Follow, At(Dir));
  try
    while Walk.Next(Path, Dirs, Files, Fd) do
    begin
      Size := 0;
      for I := 0 to Files.Count - 1 do
        Size := Size + OsPosix.StatAt(Fd, Files[I], False).st_size;
      Here := Os.OsFstat(Fd);
      There := OsPosix.StatAt(At(Dir), Path);
      SetLength(Rows, Length(Rows) + 1);
      Rows[High(Rows)] := Path + '[' + Join(SortedList(Dirs), ',') + '][' +
        Join(SortedList(Files), ',') + ']' + IntToStr(Size) +
        B((Here.st_ino = There.st_ino) and (Here.st_dev = There.st_dev));
      if TopDown then
      begin
        Kept := SortedList(Dirs);
        Dirs.Clear;
        for Path in Kept do
        begin
          Drop := False;
          for Name in Gone do
            Drop := Drop or (Name = Path);
          if not Drop then
            Dirs.Add(Path);
        end;
      end;
    end;
  finally
    Walk.Free;
  end;
  if not TopDown then
    Rows := Sorted(Rows);
  Result := Join(Rows, ' ') + WalkErrors;
  if Rows = nil then
    Delete(Result, 1, 1);
end;

{ a child that ends with a code or a signal, and four ways to wait for it }
function ChildText(const How: string; N: Integer): string;
var
  Pid, P, Status: Integer;
  Info: TWaitIdResult;
  Usage: TRusage;
begin
  Pid := Os.OsFork;
  if Pid = 0 then
  begin
    if N < 0 then
    begin
      Os.OsKill(Os.OsGetpid, -N);
      SysUtils.Sleep(10000);
    end;
    Os.OsExit(N);
  end;
  if How = 'waitid' then
  begin
    TestKit.Check(OsPosix.WaitId(OsPosix.P_PID, Pid, OsPosix.WEXITED, Info),
      'waitid gives a result');
    TestKit.CheckInt64(Pid, Info.si_pid, 'the process of waitid');
    Exit(Format('%d %d %d', [Info.si_signo, Info.si_status, Info.si_code]));
  end;
  if How = 'nowait' then
  begin
    OsPosix.WaitId(OsPosix.P_PID, Pid, OsPosix.WEXITED or OsPosix.WNOWAIT,
      Info);
    P := Os.OsWaitpid(Pid, 0, Status);
    Exit(Format('%d %s %d', [Info.si_status, B(P = Pid), Status]));
  end;
  if How = 'wait4' then
    P := OsPosix.Wait4(Pid, 0, Status, Usage)
  else
    P := OsPosix.Wait3(0, Status, Usage);
  Result := Format('%s %d %s', [B(P = Pid), Status, B(Usage.ru_utime >= 0)]);
end;

function PtyText(Rows, Cols: Integer): string;
var
  Master, Slave: Integer;
  Size: array[0..3] of Word;
begin
  OsPosix.OpenPty(Master, Slave);
  try
    Size[0] := Rows;
    Size[1] := Cols;
    Size[2] := 0;
    Size[3] := 0;
    c_ioctl(Master, C_TIOCSWINSZ, @Size);
    Result := B(Os.OsIsatty(Master)) + ' ' +
      B(Os.OsGetInheritable(Slave)) + ' ' +
      B(System.Copy(OsPosix.TtyName(Slave), 1, 9) = '/dev/pts/') + ' ' +
      OsPosix.GetTerminalSize(Slave).Repr;
  finally
    Os.OsClose(Master);
    Os.OsClose(Slave);
  end;
end;

function EventText(InitVal, Flags: Integer; const Todo: string): string;
var
  Fd: Integer;
  Op, Part: string;
begin
  Result := '';
  Fd := OsPosix.EventFd(InitVal, Flags);
  try
    for Op in Split(Todo, ',') do
    begin
      Part := '';
      try
        if Op = 'r' then
          Part := UIntToStr(OsPosix.EventFdRead(Fd))
        else
          OsPosix.EventFdWrite(Fd, StrToQWord(Op));
      except
        on E: EPyOSError do
          Part := E.PyName + ' ' + E.Message;
      end;
      if (Part <> '') and (Result <> '') then
        Result := Result + ' ';
      Result := Result + Part;
    end;
  finally
    Os.OsClose(Fd);
  end;
end;

function SpliceText(OutFd, InFd: Integer; const Offset: string;
  Count: Integer): string;
var
  R, W: Integer;
  N, M: Int64;
begin
  Os.OsPipe(R, W);
  try
    if Offset = '' then
      N := OsPosix.Splice(InFd, W, Count)
    else
      N := OsPosix.Splice(InFd, W, Count, StrToInt64(Offset));
    M := OsPosix.Splice(R, OutFd, N);
    Result := IntToStr(N) + ' ' + IntToStr(M);
  finally
    Os.OsClose(R);
    Os.OsClose(W);
  end;
end;

function ReadVText(Fd: Integer; const Sizes, Offset: string): string;
var
  Bufs: array of TByteArray;
  S: TStringArray;
  I: Integer;
  N: Int64;
begin
  S := Split(Sizes, ',');
  Bufs := nil;
  SetLength(Bufs, Length(S));
  for I := 0 to High(S) do
    SetLength(Bufs[I], StrToInt(S[I]));
  if Offset = '' then
    N := OsPosix.ReadV(Fd, Bufs)
  else
    N := OsPosix.PReadV(Fd, Bufs, StrToInt64(Offset));
  for I := 0 to High(S) do
    S[I] := StringReplace(TextOf(Bufs[I]), #0, '~', [rfReplaceAll]);
  Result := IntToStr(N) + ' ' + Join(S, '/');
end;

function WriteVText(Fd: Integer; const Parts, Offset: string): string;
var
  Bufs: array of TByteArray;
  S: TStringArray;
  I: Integer;
begin
  S := Split(Parts, ',');
  Bufs := nil;
  SetLength(Bufs, Length(S));
  for I := 0 to High(S) do
    Bufs[I] := BytesOf(S[I]);
  if Offset = '' then
    Result := IntToStr(OsPosix.WriteV(Fd, Bufs))
  else
    Result := IntToStr(OsPosix.PWriteV(Fd, Bufs, StrToInt64(Offset)));
end;

function UserAttributes(const A: TStringArray): string;
var
  Name: string;
  Kept: TStringArray;
begin
  { the system can have some of its own }
  Kept := nil;
  for Name in Sorted(A) do
    if System.Copy(Name, 1, 5) = 'user.' then
    begin
      SetLength(Kept, Length(Kept) + 1);
      Kept[High(Kept)] := Name;
    end;
  Result := Join(Kept, ',');
end;

procedure SetIds(const A: TStringArray);
var
  V: array[1..3] of Int64;
  I: Integer;
begin
  V[1] := 0;
  V[2] := 0;
  V[3] := 0;
  for I := 2 to High(A) do
    V[I - 1] := StrToInt64(A[I]);
  case A[1] of
    'setuid': OsPosix.SetUid(V[1]);
    'setgid': OsPosix.SetGid(V[1]);
    'seteuid': OsPosix.SetEUid(V[1]);
    'setegid': OsPosix.SetEGid(V[1]);
    'setreuid': OsPosix.SetReUid(V[1], V[2]);
    'setregid': OsPosix.SetReGid(V[1], V[2]);
    'setresuid': OsPosix.SetResUid(V[1], V[2], V[3]);
    'setresgid': OsPosix.SetResGid(V[1], V[2], V[3]);
  else
    raise Exception.Create('no such function: ' + A[1]);
  end;
end;

function IsNumber(const S: string; out N: Integer): Boolean;
begin
  Result := TryStrToInt(S, N);
end;

function UserOf(const S: string; Me: Int64): Int64;
begin
  if S = 'me' then
    Result := Me
  else
    Result := StrToInt64(S);
end;

function MaskOf(const S: string): TIntArray;
var
  P: string;
begin
  Result := nil;
  for P in Split(S, ',') do
    if P <> '' then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := StrToInt(P);
    end;
end;

function SameInts(const X, Y: TIntArray): Boolean;
var
  I: Integer;
begin
  Result := Length(X) = Length(Y);
  if Result then
    for I := 0 to High(X) do
      Result := Result and (X[I] = Y[I]);
end;

{ one step; 'ok' for a function that gives nothing }
function DoStep(const Op: string): string;
var
  A: TStringArray;
  Fd, N, Status, Flags: Integer;
  St: TOsStatResult;
  Usage: TRusage;
  Info: TWaitIdResult;
  Data: TByteArray;
  Cpus: TIntArray;
  Groups: TInt64Array;
  I: Integer;
  Dev: QWord;
  Text: string;
begin
  A := Split(Op, '|');
  Result := 'ok';
  case A[0] of
    'w':
      begin
        Fd := Os.OsOpen(A[1], Os.O_WRONLY or Os.O_CREAT or Os.O_TRUNC, &666);
        Os.OsWrite(Fd, BytesOf(A[2]));
        Os.OsClose(Fd);
      end;
    'cat':
      begin
        Fd := Os.OsOpen(A[1], Os.O_RDONLY);
        Result := TextOf(Os.OsRead(Fd, 1000));
        Os.OsClose(Fd);
      end;
    'dirs': Os.OsMakedirs(A[1]);
    'ls': Result := Join(Sorted(Os.OsListdir(A[1])), ',');
    'opendir':
      SetFd(A[1], Os.OsOpen(A[2], Os.O_RDONLY or Os.O_DIRECTORY));
    'close':
      begin
        Os.OsClose(FdOf(A[1]));
        SetFd(A[1], -1);
      end;
    'open':
      begin
        case A[4] of
          'r': Flags := Os.O_RDONLY;
          'w': Flags := Os.O_RDWR or Os.O_CREAT;
        else
          Flags := Os.O_RDWR or Os.O_CREAT or Os.O_EXCL;
        end;
        Fd := OsPosix.OpenAt(At(A[2]), A[3], Flags, OctToInt(A[5]));
        SetFd(A[1], Fd);
        Result := B(Os.OsGetInheritable(Fd));
      end;
    'write': Result := IntToStr(Os.OsWrite(FdOf(A[1]), BytesOf(A[2])));
    'stat':
      Result := StatText(OsPosix.StatAt(At(A[1]), A[2], A[3] = '1'));
    'times':
      begin
        St := OsPosix.StatAt(At(A[1]), A[2], False);
        Result := IntToStr(St.st_atime_ns) + ' ' + IntToStr(St.st_mtime_ns);
      end;
    'access':
      Result := B(OsPosix.AccessAt(At(A[1]), A[2], StrToInt(A[3]),
        A[4] = '1', A[5] = '1'));
    'chmod': OsPosix.ChmodAt(At(A[1]), A[2], OctToInt(A[3]));
    'chown':
      OsPosix.ChownAt(At(A[1]), A[2], UserOf(A[3], Os.OsGetuid),
        UserOf(A[4], Os.OsGetgid), A[5] = '1');
    'link': OsPosix.LinkAt(At(A[1]), A[2], At(A[3]), A[4], A[5] = '1');
    'mkdir': OsPosix.MkdirAt(At(A[1]), A[2], OctToInt(A[3]));
    'mkfifo': OsPosix.MkfifoAt(At(A[1]), A[2], OctToInt(A[3]));
    'mknod': OsPosix.MknodAt(At(A[1]), A[2], OctToInt(A[3]));
    'readlink': Result := OsPosix.ReadlinkAt(At(A[1]), A[2]);
    'rename': OsPosix.RenameAt(At(A[1]), A[2], At(A[3]), A[4]);
    'rmdir': OsPosix.RmdirAt(At(A[1]), A[2]);
    'symlink': OsPosix.SymlinkAt(A[1], At(A[2]), A[3]);
    'spawn': Result := SpawnText(A);
    'unlink': OsPosix.UnlinkAt(At(A[1]), A[2]);
    'utime':
      OsPosix.UtimeNsAt(At(A[1]), A[2], StrToInt64(A[3]), StrToInt64(A[4]),
        A[5] = '1');
    'lsfd': Result := Join(Sorted(OsPosix.ListdirFd(FdOf(A[1]))), ',');
    'scan': Result := ScanText(FdOf(A[1]));
    'fwalk':
      Result := WalkText(A[1], A[2], A[3] = '1', A[4] = '1', A[5]);
    'fchmod': OsPosix.FChmod(FdOf(A[1]), OctToInt(A[2]));
    'fchown':
      OsPosix.FChown(FdOf(A[1]), StrToInt64(A[2]), StrToInt64(A[3]));
    'fchdir': OsPosix.FChdir(FdOf(A[1]));
    'chroot': OsPosix.Chroot(A[1]);
    'dev':
      begin
        Dev := StrToQWord(A[1]);
        Result := IntToStr(OsPosix.Major(Dev)) + ' ' +
          IntToStr(OsPosix.Minor(Dev)) + ' ' +
          UIntToStr(OsPosix.MakeDev(OsPosix.Major(Dev),
          OsPosix.Minor(Dev)));
      end;
    'statvfs':
      Result := '''' + System.Copy(OsPosix.StatVfs(A[1]).Repr, 4, 14) + '''';
    'fstatvfs':
      Result := '''' + System.Copy(OsPosix.FStatVfs(FdOf(A[1])).Repr, 4, 14) +
        '''';
    'lockf': OsPosix.Lockf(FdOf(A[1]), StrToInt(A[2]), StrToInt64(A[3]));
    'fallocate':
      OsPosix.PosixFallocate(FdOf(A[1]), StrToInt64(A[2]),
        StrToInt64(A[3]));
    'fadvise':
      OsPosix.PosixFadvise(FdOf(A[1]), StrToInt64(A[2]), StrToInt64(A[3]),
        StrToInt(A[4]));
    'fdatasync': OsPosix.FDataSync(FdOf(A[1]));
    'sendfile':
      if A[3] = '' then
        Result := IntToStr(OsPosix.SendFile(FdOf(A[1]), FdOf(A[2]),
          SizeUInt(StrToInt(A[4]))))
      else
        Result := IntToStr(OsPosix.SendFile(FdOf(A[1]), FdOf(A[2]),
          StrToInt64(A[3]), StrToInt(A[4])));
    'splice':
      Result := SpliceText(FdOf(A[1]), FdOf(A[2]), A[3], StrToInt(A[4]));
    'readv', 'writev':
      begin
        Text := '';
        if Length(A) > 3 then
          Text := A[3];
        if A[0] = 'readv' then
          Result := ReadVText(FdOf(A[1]), A[2], Text)
        else
          Result := WriteVText(FdOf(A[1]), A[2], Text);
      end;
    'seek':
      Result := IntToStr(Os.OsLseek(FdOf(A[1]), StrToInt64(A[2]),
        StrToInt(A[3])));
    'eventfd':
      Result := EventText(StrToInt(A[1]), StrToInt(A[2]), A[3]);
    'memfd':
      begin
        Fd := OsPosix.MemfdCreate(A[2], StrToInt(A[3]));
        SetFd(A[1], Fd);
        Result := B(Os.OsGetInheritable(Fd));
      end;
    'setx':
      OsPosix.SetXattr(A[1], A[2],
        BytesOf(Times(A[3], StrToInt(A[4]))), StrToInt(A[5]), A[6] = '1');
    'getx':
      begin
        Data := OsPosix.GetXattr(A[1], A[2], A[3] = '1');
        Result := IntToStr(Length(Data)) + ' ' +
          System.Copy(TextOf(Data), 1, 20);
      end;
    'listx': Result := UserAttributes(OsPosix.ListXattr(A[1], A[2] = '1'));
    'delx': OsPosix.RemoveXattr(A[1], A[2], A[3] = '1');
    'fsetx': OsPosix.SetXattr(FdOf(A[1]), A[2], BytesOf(A[3]));
    'fgetx': Result := TextOf(OsPosix.GetXattr(FdOf(A[1]), A[2]));
    'flistx': Result := UserAttributes(OsPosix.ListXattr(FdOf(A[1])));
    'fdelx': OsPosix.RemoveXattr(FdOf(A[1]), A[2]);
    'termsize': Result := OsPosix.GetTerminalSize(FdOf(A[1])).Repr;
    'ttyname': Result := OsPosix.TtyName(FdOf(A[1]));
    'ctermid': Result := OsPosix.CTermId;
    'pty': Result := PtyText(StrToInt(A[1]), StrToInt(A[2]));
    'tcget': Result := IntToStr(OsPosix.TcGetPgrp(FdOf(A[1])));
    'tcset': OsPosix.TcSetPgrp(FdOf(A[1]), 1);
    'getpgid':
      Result := B(OsPosix.GetPGid(StrToInt(A[1])) = OsPosix.GetPGrp);
    'setpgid': OsPosix.SetPGid(StrToInt(A[1]), StrToInt(A[2]));
    'getsid': Result := B(OsPosix.GetSid(StrToInt(A[1])) > 0);
    'killpg': OsPosix.KillPg(StrToInt(A[1]), StrToInt(A[2]));
    'getprio':
      begin
        N := OsPosix.GetPriority(StrToInt(A[1]), StrToInt(A[2]));
        Result := B((N > -21) and (N < 20));
      end;
    'setprio': OsPosix.SetPriority(StrToInt(A[1]), StrToInt(A[2]), 0);
    'setid': SetIds(A);
    'grouplist':
      begin
        Groups := OsPosix.GetGroupList(A[1], StrToInt64(A[2]));
        Result := '';
        for I := 0 to High(Groups) do
        begin
          if I > 0 then
            Result := Result + ',';
          Result := Result + IntToStr(Groups[I]);
        end;
      end;
    'child': Result := ChildText(A[1], StrToInt(A[2]));
    'status':
      Result := B(OsPosix.WCOREDUMP(StrToInt(A[1]))) +
        B(OsPosix.WIFCONTINUED(StrToInt(A[1])));
    'waitid':
      if OsPosix.WaitId(StrToInt(A[1]), StrToInt(A[2]), StrToInt(A[3]),
        Info) then
        Result := Info.Repr
      else
        Result := 'None';
    'wait3': Result := IntToStr(OsPosix.Wait3(0, Status, Usage));
    'setns': OsPosix.SetNs(FdOf(A[1]), StrToInt(A[2]));
    'unshare': OsPosix.Unshare(StrToInt(A[1]));
    'pidfd':
      Result := IntToStr(OsPosix.PidFdOpen(StrToInt(A[1]),
        StrToInt(A[2])));
    'prio':
      Result := IntToStr(OsPosix.SchedGetPriorityMin(StrToInt(A[1]))) +
        ' ' + IntToStr(OsPosix.SchedGetPriorityMax(StrToInt(A[1])));
    'sched':
      Result := IntToStr(OsPosix.SchedGetScheduler(StrToInt(A[1]))) + ' ' +
        IntToStr(OsPosix.SchedGetParam(StrToInt(A[1])));
    'setsched':
      OsPosix.SchedSetScheduler(StrToInt(A[1]), StrToInt(A[2]),
        StrToInt(A[3]));
    'setparam': OsPosix.SchedSetParam(StrToInt(A[1]), StrToInt(A[2]));
    'interval':
      Result := B(OsPosix.SchedRrGetInterval(StrToInt(A[1])) >= 0);
    'yield': OsPosix.SchedYield;
    'affinity':
      begin
        Cpus := OsPosix.SchedGetAffinity(StrToInt(A[1]));
        OsPosix.SchedSetAffinity(StrToInt(A[1]), Cpus);
        Result := B(SameInts(OsPosix.SchedGetAffinity(0), Cpus));
      end;
    'setaff': OsPosix.SchedSetAffinity(0, MaskOf(A[1]));
    'sysconf':
      if IsNumber(A[1], N) then
        Result := IntToStr(OsPosix.Sysconf(N))
      else
        Result := IntToStr(OsPosix.Sysconf(A[1]));
    'confstr':
      begin
        if not IsNumber(A[1], N) then
          Status := Ord(OsPosix.Confstr(A[1], Text))
        else
          Status := Ord(OsPosix.Confstr(N, Text));
        if Status = 0 then
          Result := 'None'
        else
          Result := StringX.PythonReprStr(Text);
      end;
    'pathconf':
      if IsNumber(A[2], N) then
        Result := IntToStr(OsPosix.Pathconf(A[1], N))
      else
        Result := IntToStr(OsPosix.Pathconf(A[1], A[2]));
    'fpathconf':
      if IsNumber(A[2], N) then
        Result := IntToStr(OsPosix.FPathconf(FdOf(A[1]), N))
      else
        Result := IntToStr(OsPosix.FPathconf(FdOf(A[1]), A[2]));
  else
    raise Exception.Create('no such step: ' + Op);
  end;
end;

{ ': 7' at the end of a message, the number of an open file }
function HideFd(const Msg: string): string;
var
  I: Integer;
begin
  Result := Msg;
  I := Length(Msg);
  while (I > 0) and (Msg[I] in ['0'..'9']) do
    Dec(I);
  if (I > 1) and (I < Length(Msg)) and (System.Copy(Msg, I - 1, 2) = ': ') then
    Result := System.Copy(Msg, 1, I) + '<fd>';
end;

function RunStep(const Op: string): string;
begin
  try
    Result := DoStep(Op);
  except
    on E: EPyError do
      Result := 'ERR ' + E.PyName + ': ' + HideFd(E.Message);
  end;
end;

procedure CloseAll;
var
  C: AnsiChar;
begin
  for C := Low(Fds) to High(Fds) do
  begin
    if Fds[C] >= 0 then
      Os.OsClose(Fds[C]);
    Fds[C] := -1;
  end;
end;

procedure Play(const Steps: array of TStep);
var
  I, Session: Integer;
  Old, Dir: string;
begin
  Old := Os.OsGetcwd;
  Dir := '';
  Session := 0;
  Os.OsUmask(&22);
  for I := 0 to High(Steps) do
  begin
    if Steps[I].Op <> '' then
    begin
      TestKit.CheckStr(Steps[I].Res, RunStep(Steps[I].Op),
        Format('session %d, step %d: %s', [Session, I, Steps[I].Op]));
      Continue;
    end;
    { a new directory for the next session }
    CloseAll;
    Os.OsChdir(Old);
    if Dir <> '' then
      Shutil.RmTree(Dir);
    Dir := Tempfile.Mkdtemp;
    Os.OsChdir(Dir);
    Inc(Session);
  end;
  CloseAll;
  Os.OsChdir(Old);
  Shutil.RmTree(Dir);
end;

{ some file systems have no extended attributes }
function HasXattr: Boolean;
var
  Name: string;
  Fd: Integer;
begin
  Name := Tempfile.MkstempPath;
  Fd := Os.OsOpen(Name, Os.O_RDWR);
  try
    try
      OsPosix.SetXattr(Fd, 'user.test', BytesOf('x'));
      Result := True;
    except
      on E: EPyOSError do
        Result := E.Errno <> C_ENOTSUP;
    end;
  finally
    Os.OsClose(Fd);
    Os.OsRemove(Name);
  end;
end;

procedure TestNullBytes;
var
  Msg: string;
begin
  Msg := '';
  try
    OsPosix.MkdirAt(OsPosix.AT_FDCWD, 'a'#0'b');
  except
    on E: EPyValueError do
      Msg := E.Message;
  end;
  TestKit.CheckStr('mkdir: embedded null character in path', Msg,
    'a path with a zero byte');
end;

{ what the machine says must agree with itself }
procedure TestMachine;
var
  A, C: TStatVfsResult;
  Fd, Master, Pid, Status: Integer;
  R, E, S: Int64;
  Text: string;
  Part: TByteArray;
begin
  A := OsPosix.StatVfs('/');
  Fd := Os.OsOpen('/', Os.O_RDONLY);
  C := OsPosix.FStatVfs(Fd);
  TestKit.CheckInt64(A.f_blocks, C.f_blocks, 'the blocks of the root');
  TestKit.CheckInt64(A.f_namemax, C.f_namemax, 'the longest name');
  TestKit.CheckInt64(OsPosix.FPathconf(Fd, 'PC_NAME_MAX'), A.f_namemax,
    'the longest name, from pathconf');
  Os.OsClose(Fd);
  TestKit.Check(A.f_frsize > 0, 'the size of a block');
  TestKit.CheckInt64(OsPosix.Sysconf('SC_PAGESIZE'),
    OsPosix.Sysconf('SC_PAGE_SIZE'), 'the size of a page');
  TestKit.CheckInt64(Os.OsCpuCount,
    OsPosix.Sysconf('SC_NPROCESSORS_ONLN'), 'the processors');
  OsPosix.GetResUid(R, E, S);
  TestKit.CheckInt64(Os.OsGetuid, R, 'the real user');
  TestKit.CheckInt64(Os.OsGeteuid, E, 'the effective user');
  OsPosix.GetResGid(R, E, S);
  TestKit.CheckInt64(Os.OsGetgid, R, 'the real group');
  TestKit.CheckInt64(Os.OsGetegid, E, 'the effective group');
  OsPosix.Sync;
  { a child with a terminal of its own }
  Pid := OsPosix.ForkPty(Master);
  if Pid = 0 then
  begin
    { the terminal is its standard output, and controls it }
    Text := 'no';
    if Os.OsIsatty(1) and (OsPosix.TcGetPgrp(0) = OsPosix.GetPGrp) and
      (OsPosix.GetSid(0) = Os.OsGetpid) then
      Text := 'yes';
    Os.OsWrite(1, BytesOf(Text));
    Os.OsExit(6);
  end;
  Text := '';
  repeat
    try
      Part := Os.OsRead(Master, 100);
    except
      { Linux says EIO when the child is gone }
      on EPyOSError do
        Part := nil;
    end;
    Text := Text + TextOf(Part);
  until Part = nil;
  Os.OsClose(Master);
  Os.OsWaitpid(Pid, 0, Status);
  TestKit.CheckStr('yes', Text, 'the child has a terminal');
  TestKit.CheckInt(6, Os.WEXITSTATUS(Status), 'the code of the child');
  { abort ends with SIGABRT }
  Pid := Os.OsFork;
  if Pid = 0 then
    OsPosix.Abort;
  Os.OsWaitpid(Pid, 0, Status);
  TestKit.CheckInt(6, Os.WTERMSIG(Status), 'the signal of abort');
end;

{ no descriptor may stay open, even when the walk is left in the middle }
procedure TestWalkCloses;
var
  Dir, Path: string;
  Walk: TFwalk;
  Dirs, Files: TStringList;
  Before, After, Fd, I: Integer;
begin
  Dir := Tempfile.Mkdtemp;
  Os.OsMakedirs(Dir + '/a/b/c');
  Before := Length(Os.OsListdir('/proc/self/fd'));
  for I := 1 to 4 do
  begin
    Walk := TFwalk.Create(Dir, Odd(I));
    Walk.Next(Path, Dirs, Files, Fd);
    if I > 2 then
      Walk.Next(Path, Dirs, Files, Fd);
    Walk.Free;
  end;
  After := Length(Os.OsListdir('/proc/self/fd'));
  TestKit.CheckInt(Before, After, 'the walk closes its directories');
  Shutil.RmTree(Dir);
end;

{ the answers are from CPython 3.12.3 of Ubuntu; the build that the steps come
  from was made without these two }
procedure TestCopyAndRandom;
var
  Dir: string;
  Src, Dst: Integer;

  procedure Copies(const Expected: string; Count: Int64;
    OffsetSrc: Int64 = OsPosix.cNoOffset;
    OffsetDst: Int64 = OsPosix.cNoOffset);
  var
    Got: string;
  begin
    try
      Got := IntToStr(OsPosix.CopyFileRange(Src, Dst, Count, OffsetSrc,
        OffsetDst));
    except
      on E: Exception do
        Got := E.Message;
    end;
    TestKit.CheckStr(Expected, Got, 'copy_file_range ' + IntToStr(Count));
  end;

  procedure Randoms(const Expected: string; Size: Int64;
    Flags: LongWord = 0);
  var
    Got: string;
  begin
    try
      Got := IntToStr(Length(OsPosix.GetRandom(Size, Flags)));
    except
      on E: Exception do
        Got := E.Message;
    end;
    TestKit.CheckStr(Expected, Got, 'getrandom ' + IntToStr(Size));
  end;

begin
  Dir := Tempfile.Mkdtemp;
  Dst := Os.OsOpen(Dir + '/s', Os.O_WRONLY or Os.O_CREAT);
  Os.OsWrite(Dst, BytesOf('0123456789'));
  Os.OsClose(Dst);
  Src := Os.OsOpen(Dir + '/s', Os.O_RDONLY);
  Dst := Os.OsOpen(Dir + '/d', Os.O_RDWR or Os.O_CREAT);
  Copies('4', 4);
  Copies('3', 3);
  Copies('2', 100, 8, 1);
  Copies('3', 100);
  Copies('0', 100);
  Copies('0', 0);
  Copies('negative value for ''count'' not allowed', -1);
  Copies('[Errno 75] Value too large for defined data type', 5, -3);
  Os.OsClose(Src);
  Src := BadFd;
  Copies('[Errno 9] Bad file descriptor', 5);
  Os.OsLseek(Dst, 0, 0);
  TestKit.CheckStr('0893456789', TextOf(Os.OsRead(Dst, 100)),
    'what copy_file_range wrote');
  Os.OsClose(Dst);
  Shutil.RmTree(Dir);
  Randoms('0', 0);
  Randoms('1', 1);
  Randoms('300', 300);
  Randoms('16', 16, OsPosix.GRND_NONBLOCK);
  Randoms('16', 16, OsPosix.GRND_RANDOM);
  Randoms('[Errno 22] Invalid argument', 16, 64);
  Randoms('[Errno 22] Invalid argument', -1);
  TestKit.Check(TextOf(OsPosix.GetRandom(32)) <>
    TextOf(OsPosix.GetRandom(32)), 'two random numbers differ');
end;

{ setsid=True, which the build that the steps come from does not have either }
procedure TestSpawnSetSid;
begin
  TestKit.CheckStr('group1 sid1 exit0', SpawnText(Split(
    'spawn|posix_spawn|/bin/sh|sh~-c~exit 0|||setsid=1', '|')),
    'a session of its own');
  try
    SpawnText(Split(
      'spawn|posix_spawn|/bin/sh|sh~-c~|||setsid=1~setpgroup=0', '|'));
    TestKit.Check(False, 'a session and a group');
  except
    on E: EPyPermissionError do
      TestKit.CheckStr('[Errno 1] Operation not permitted: ''/bin/sh''',
        E.Message, 'a session and a group');
  end;
end;

{ the constants and the sets, against those of CPython }
procedure TestNames;
begin
  TestKit.CheckStr(cSupportsDirFd, Join(SUPPORTS_DIR_FD, ','),
    'supports_dir_fd');
  TestKit.CheckStr(cSupportsEffectiveIds, Join(SUPPORTS_EFFECTIVE_IDS, ','),
    'supports_effective_ids');
  TestKit.CheckStr(cSupportsFd, Join(SUPPORTS_FD, ','), 'supports_fd');
  TestKit.CheckStr(cSupportsFollowSymlinks,
    Join(SUPPORTS_FOLLOW_SYMLINKS, ','), 'supports_follow_symlinks');
  TestKit.CheckInt64(2281701376, OsPosix.MFD_HUGE_16GB, 'MFD_HUGE_16GB');
  TestKit.CheckInt64(2080374784, OsPosix.MFD_HUGE_2GB, 'MFD_HUGE_2GB');
  TestKit.CheckInt64(1073741824, OsPosix.MFD_HUGE_64KB, 'MFD_HUGE_64KB');
end;

{$ENDIF}

begin
  {$IFDEF UNIX}
  FillChar(Fds, SizeOf(Fds), $FF);
  Sink := TErrorSink.Create;
  Play(Steps);
  Play(SpawnSteps);
  if HasXattr then
    Play(XattrSteps)
  else
    WriteLn('no extended attributes in the temporary directory');
  TestNullBytes;
  TestMachine;
  TestWalkCloses;
  TestCopyAndRandom;
  TestSpawnSetSid;
  TestNames;
  Sink.Free;
  {$ELSE}
  { Python has none of this on Windows; the unit only has to compile }
  TestKit.Check(True, 'the unit compiles');
  {$ENDIF}
  Halt(TestKit.TestFinish);
end.
