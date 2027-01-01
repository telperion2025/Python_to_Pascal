{ resource_tracker.py, and how programs are started with a few open
  descriptors }

{$IFDEF UNIX}
const
  { this program as the process that removes what is left behind }
  TRACKER_OPTION = '--multiprocessing-tracker';
  RESOURCE_KINDS: array[0..2] of string = ('noop', 'semaphore',
    'shared_memory');

procedure c_exit(Code: LongInt); cdecl; external 'c' name '_exit';
function c_fork: LongInt; cdecl; external 'c' name 'fork';
function c_execv(Path: PChar; Argv: PPChar): LongInt; cdecl;
  external 'c' name 'execv';

procedure RemoveResource(Kind: Integer; const Name: string); forward;

procedure SetCloseOnExec(Fd: LongInt);
begin
  { other programs started from here do not get it }
  fpFcntl(Fd, F_SETFD, 1 { FD_CLOEXEC });
end;

procedure OpenPipe(out R, W: LongInt);
var
  Fds: TFilDes;
begin
  if fpPipe(Fds) < 0 then
    raise PyOSError(fpGetErrno);
  R := Fds[0];
  W := Fds[1];
  SetCloseOnExec(R);
  SetCloseOnExec(W);
end;

{ closes the descriptors from First to Last }
procedure CloseRange(First, Last: LongInt);
var
  I: LongInt;
begin
  if First > Last then
    Exit;
  {$IFDEF LINUX}
  { close_range, which old systems do not have }
  if do_syscall(436, First, Last, 0) = 0 then
    Exit;
  {$ENDIF}
  { one by one that would take too long }
  if Last > 65535 then
    Last := 65535;
  for I := First to Last do
    fpClose(I);
end;

{ Starts the program with the descriptors Fds and nothing else. After the
  fork only system calls are made. }
function SpawnPassFds(const Path: string; const Args: array of string;
  Fds: array of LongInt): Integer;
var
  Argv: array of PChar;
  I, J, T, First, Err: LongInt;
  ErrR, ErrW: LongInt;
begin
  Argv := nil;
  { one more for the pointer nil at the end }
  SetLength(Argv, Length(Args) + 1);
  for I := 0 to High(Args) do
    Argv[I] := PChar(Args[I]);
  OpenPipe(ErrR, ErrW);
  Result := c_fork;
  if Result = 0 then
  begin
    { these must stay open in the new program }
    for I := 0 to High(Fds) do
      fpFcntl(Fds[I], F_SETFD, 0);
    { sort them, with the pipe for the error }
    for I := 0 to High(Fds) - 1 do
      for J := I + 1 to High(Fds) do
        if Fds[J] < Fds[I] then
        begin
          T := Fds[I];
          Fds[I] := Fds[J];
          Fds[J] := T;
        end;
    { 0 to 2 are the streams, which stay }
    First := 3;
    for I := 0 to High(Fds) do
    begin
      { the pipe for the error lies in the gap, so leave it }
      if (ErrW >= First) and (ErrW < Fds[I]) then
      begin
        CloseRange(First, ErrW - 1);
        First := ErrW + 1;
      end;
      CloseRange(First, Fds[I] - 1);
      if Fds[I] >= First then
        First := Fds[I] + 1;
    end;
    { it can also lie behind all others }
    if ErrW >= First then
    begin
      CloseRange(First, ErrW - 1);
      First := ErrW + 1;
    end;
    { all the rest }
    CloseRange(First, High(LongInt));
    { comes back only when it fails }
    c_execv(PChar(Path), @Argv[0]);
    Err := fpGetCErrno;
    { the parent reads it from the pipe }
    fpWrite(ErrW, Err, SizeOf(Err));
    c_exit(255);
  end;
  Err := 0;
  if Result < 0 then
    Err := fpGetCErrno;
  { so the read ends when the child has closed its end }
  fpClose(ErrW);
  if Result > 0 then
  begin
    repeat
      I := fpRead(ErrR, Err, SizeOf(Err));
    until (I >= 0) or (fpGetErrno <> ESysEINTR);
    { closed without a word, so the program runs }
    if I <> SizeOf(Err) then
      Err := 0
    else
      { the child has ended already }
      fpWaitPid(Result, J, 0);
  end;
  fpClose(ErrR);
  if Err <> 0 then
    raise PyOSError(Err, PythonReprBytes(Path));
end;

{ Line is the one of resource_tracker.py }
procedure TrackerWarning(const Msg: string; Line: Integer);
begin
  Warnings.Warn('resource_tracker: ' + Msg, nil, 'resource_tracker.py',
    Line);
end;

{ ---- the side of the programs ---- }

var
  TrackerLock: TRTLCriticalSection;
  { the end of the pipe to the tracker, -1 without one }
  TrackerFd: LongInt = -1;
  { 0 if another process has started it }
  TrackerPid: TPid = 0;

{ inside of a library there is no program that could be the tracker }
function HasTracker: Boolean;
begin
  Result := not IsLibrary;
end;

procedure WriteTracker(const Line: string);
var
  N: SizeInt;
begin
  { such a short message goes through the pipe in one piece }
  if Length(Line) > 512 then
    raise EPyValueError.Create('msg too long');
  repeat
    N := fpWrite(TrackerFd, Line[1], Length(Line));
  until (N >= 0) or (fpGetErrno <> ESysEINTR);
  if N < 0 then
    raise PyOSError(fpGetErrno);
end;

function TrackerAlive: Boolean;
begin
  { nobody reads any more if it has ended }
  try
    WriteTracker('PROBE:0:noop'#10);
    Result := True;
  except
    on E: EPyOSError do
      Result := False;
  end;
end;

procedure IgnoreSigPipe; forward;

{ the caller has TrackerLock }
procedure StartTracker;
var
  R, W, Status: LongInt;
  Mask, Old: TSigSet;
begin
  if TrackerFd >= 0 then
  begin
    if TrackerAlive then
      Exit;
    fpClose(TrackerFd);
    TrackerFd := -1;
    { take its exit code, so that it does not stay in the list }
    if TrackerPid > 0 then
      fpWaitPid(TrackerPid, Status, 0);
    TrackerPid := 0;
    TrackerWarning('process died unexpectedly, relaunching.  Some ' +
      'resources might leak.', 147);
  end;
  IgnoreSigPipe;
  OpenPipe(R, W);
  try
    { ctrl-C must not hit it before it can ignore that }
    fpSigEmptySet(Mask);
    fpSigAddSet(Mask, SIGINT);
    fpSigAddSet(Mask, SIGTERM);
    fpSigProcMask(SIG_BLOCK, @Mask, @Old);
    try
      TrackerPid := SpawnPassFds(ParamStr(0), [ParamStr(0), TRACKER_OPTION,
        IntToStr(R)], [R]);
    finally
      fpSigProcMask(SIG_SETMASK, @Old, nil);
    end;
  except
    fpClose(R);
    fpClose(W);
    raise;
  end;
  fpClose(R);
  TrackerFd := W;
end;

procedure MpTrackerEnsureRunning;
begin
  if not HasTracker then
    Exit;
  EnterCriticalSection(TrackerLock);
  try
    StartTracker;
  finally
    LeaveCriticalSection(TrackerLock);
  end;
end;

function MpTrackerGetFd: LongInt;
begin
  MpTrackerEnsureRunning;
  Result := TrackerFd;
end;

procedure TellTracker(const Command, Name, RType: string);
begin
  if not HasTracker then
    Exit;
  EnterCriticalSection(TrackerLock);
  try
    StartTracker;
    WriteTracker(Command + ':' + Name + ':' + RType + #10);
  finally
    LeaveCriticalSection(TrackerLock);
  end;
end;

procedure MpTrackerRegister(const Name, RType: string);
begin
  TellTracker('REGISTER', Name, RType);
end;

procedure MpTrackerUnregister(const Name, RType: string);
begin
  TellTracker('UNREGISTER', Name, RType);
end;

{ The tracker ends when nobody can write to it any more. It is waited for,
  so that its warnings come before the end of this process, but not for
  long: a process that somebody else has forked can still hold the pipe. }
procedure StopTracker;
var
  Status: LongInt;
  I: Integer;
begin
  if TrackerFd < 0 then
    Exit;
  fpClose(TrackerFd);
  TrackerFd := -1;
  if TrackerPid <= 0 then
    Exit;
  Status := 0;
  for I := 1 to 1000 do
  begin
    { it has ended, or it is not our child }
    if fpWaitPid(TrackerPid, Status, WNOHANG) <> 0 then
      Break;
    Sleep(5);
  end;
  TrackerPid := 0;
end;

{ ---- the tracker itself ---- }

{ a line like REGISTER:/mp-abc:semaphore }
procedure TrackLine(const Line: string; const Known: array of TStringList);
var
  Parts: TStringArray;
  I, Kind: Integer;
begin
  Parts := Trim(Line).Split([':']);
  if Length(Parts) <> 3 then
    raise EPyValueError.Create('not enough values to unpack (expected 3, ' +
      'got ' + IntToStr(Length(Parts)) + ')');
  Kind := High(RESOURCE_KINDS);
  while (Kind >= 0) and (RESOURCE_KINDS[Kind] <> Parts[2]) do
    Dec(Kind);
  if Kind < 0 then
    raise EPyValueError.Create('Cannot register ' + Parts[1] + ' for ' +
      'automatic cleanup: unknown resource type ' + Parts[2]);
  I := Known[Kind].IndexOf(Parts[1]);
  case Parts[0] of
    'REGISTER':
      { a set: the second time changes nothing }
      if I < 0 then
        Known[Kind].Add(Parts[1]);
    'UNREGISTER':
      if I < 0 then
        raise EPyKeyError.Create(PythonReprStr(Parts[1]))
      else
        Known[Kind].Delete(I);
    'PROBE': ;
  else
    raise EPyRuntimeError.Create('unrecognized command ' +
      PythonReprStr(Parts[0]));
  end;
end;

{ main }
procedure RunTracker(Fd: LongInt);
var
  Known: array[0..High(RESOURCE_KINDS)] of TStringList;
  Mask: TSigSet;
  Buf: array[0..1023] of Char;
  Line, S: string;
  N: SizeInt;
  I, J: Integer;
begin
  { it has to outlive ctrl-C and the end of all others }
  fpSignal(SIGINT, SignalHandler(SIG_IGN));
  fpSignal(SIGTERM, SignalHandler(SIG_IGN));
  fpSigEmptySet(Mask);
  fpSigAddSet(Mask, SIGINT);
  fpSigAddSet(Mask, SIGTERM);
  fpSigProcMask(SIG_UNBLOCK, @Mask, nil);
  { a pipe that waits for the end of the program must not wait for us }
  fpClose(0);
  fpClose(1);
  for I := 0 to High(Known) do
  begin
    Known[I] := TStringList.Create;
    Known[I].CaseSensitive := True;
  end;
  Line := '';
  repeat
    N := fpRead(Fd, Buf, SizeOf(Buf));
    if (N < 0) and (fpGetErrno = ESysEINTR) then
      Continue;
    if N <= 0 then
      { all other processes have ended }
      Break;
    SetString(S, @Buf[0], N);
    Line := Line + S;
    I := Pos(#10, Line);
    while I > 0 do
    begin
      try
        TrackLine(Copy(Line, 1, I - 1), Known);
      except
        { a wrong message does not stop it }
        on E: Exception do
          PrintExc(E);
      end;
      Delete(Line, 1, I);
      I := Pos(#10, Line);
    end;
  until False;
  for I := 0 to High(Known) do
  begin
    if Known[I].Count > 0 then
      TrackerWarning(Format('There appear to be %d leaked %s objects to ' +
        'clean up at shutdown', [Known[I].Count, RESOURCE_KINDS[I]]), 279);
    for J := 0 to Known[I].Count - 1 do
      { its process has died, so remove it here }
      try
        RemoveResource(I, Known[I][J]);
      except
        on E: Exception do
          TrackerWarning(PythonReprStr(Known[I][J]) + ': ' + E.Message,
            292);
      end;
  end;
  Flush(StdErr);
  { the program that this is has not even started }
  c_exit(0);
end;
{$ENDIF}
