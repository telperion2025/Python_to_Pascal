unit Subprocess;

{ Subprocess - Free Pascal port of Python's subprocess module (subset).

  Adaptation of CPython Lib/subprocess.py documented behavior
  (3.12 branch, SHA 40533a4) over FPC's TProcess backend:
  TPopen with captured pipes (reader/writer threads, timeouts),
  Run (subprocess.run with capture), CheckOutput
  (subprocess.check_output), CalledProcessError and
  TimeoutExpired exceptions mirroring CPython's attributes.

  Documented adaptations:
    - Text mode always: stdout/stderr/input are strings
      (UTF-8 bytes pass through); binary mode is not offered.
    - stdin is always a pipe (CPython inherits by default).
    - Args are a TStringArray executed directly (no shell);
      PATH lookup is delegated to TProcess.
    - Return codes are TProcess ExitCode values (signal deaths
      report the platform exit code, not CPython's -signal).
    - Terminate sends SIGTERM via FpKill directly: FPC 3.2.2
      TProcess.Terminate leaves WaitOnExit unusable afterwards
      (probed: child dies but WaitOnExit keeps returning False).
    - Communicate may be called once effectively; repeat calls
      return the cached outcome.
    - Programs using TPopen must list CThreads first in uses
      (pipe reader/writer threads), as with any FPC threaded
      program. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Process;

type
  ESubprocessError = class(Exception);

  ECalledProcessError = class(ESubprocessError)
  public
    ReturnCode: Integer;
    Cmd: TStringArray;
    Output: string;
    StderrText: string;
  end;

  ESubprocessTimeout = class(ESubprocessError)
  public
    Cmd: TStringArray;
    TimeoutSec: Double;
    StdoutText: string;
    StderrText: string;
  end;

  TCompletedResult = record
    Args: TStringArray;
    ReturnCode: Integer;
    Stdout: string;
    Stderr: string;
  end;

  TPipeReaderThread = class(TThread)
  private
    FStream: TStream;
    FData: TMemoryStream;
  public
    constructor Create(AStream: TStream);
    destructor Destroy; override;
    procedure Execute; override;
    function CollectedText: string;
  end;

  TPipeWriterThread = class(TThread)
  private
    FProc: TProcess;
    FData: TByteArray;
  public
    constructor Create(AProc: TProcess; const Data: TByteArray);
    procedure Execute; override;
  end;

  TPopen = class
  private
    FProc: Pointer;
    FOutThread: TPipeReaderThread;
    FErrThread: TPipeReaderThread;
    FInThread: TPipeWriterThread;
    FCmd: TStringArray;
    FCapturedOut: string;
    FCapturedErr: string;
    FCommunicated: Boolean;
    FReturnCode: Integer;
    FHasReturnCode: Boolean;
    function RunCommunicate(const Input: string;
      TimeoutSec: Double): Integer;
  public
    constructor Create(const Cmd: TStringArray;
      CaptureStdout: Boolean = True; CaptureStderr: Boolean = True);
    destructor Destroy; override;
    function Communicate(const Input: string;
      out Stdout, Stderr: string; TimeoutSec: Double = -1): Integer;
    function Wait(TimeoutSec: Double = -1): Integer;
    function Poll(out Running: Boolean): Integer;
    procedure Terminate;
    procedure Kill;
    property Cmd: TStringArray read FCmd;
    property ReturnCode: Integer read FReturnCode;
    property HasReturnCode: Boolean read FHasReturnCode;
  end;

function RunCmd(const Cmd: TStringArray; const Input: string = '';
  TimeoutSec: Double = -1; Check: Boolean = False): TCompletedResult;
function CheckOutputCmd(const Cmd: TStringArray;
  const Input: string = ''): string;

implementation

{$IFDEF UNIX}
uses
  BaseUnix;
{$ENDIF}

function CmdRepr(const Cmd: TStringArray): string;
var
  I, J: Integer;
  Arg: string;
  SQ: Char;
begin
  SQ := Chr(39);
  Result := '[';
  for I := 0 to High(Cmd) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Arg := '';
    for J := 1 to Length(Cmd[I]) do
      if Cmd[I][J] = SQ then
        Arg := Arg + Chr(92) + SQ
      else
        Arg := Arg + Cmd[I][J];
    Result := Result + SQ + Arg + SQ;
  end;
  Result := Result + ']';
end;

function MakeTimeout(const Cmd: TStringArray; TimeoutSec: Double;
  const OutText, ErrText: string): ESubprocessTimeout;
begin
  Result := ESubprocessTimeout.Create(Format(
    'Command ''%s'' timed out after %.15g seconds',
    [CmdRepr(Cmd), TimeoutSec]));
  Result.Cmd := Cmd;
  Result.TimeoutSec := TimeoutSec;
  Result.StdoutText := OutText;
  Result.StderrText := ErrText;
end;

function BytesToStr(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

function StrToBytesA(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

{ ---- pipe threads ---- }

constructor TPipeReaderThread.Create(AStream: TStream);
begin
  inherited Create(True);
  FStream := AStream;
  FData := TMemoryStream.Create;
  FreeOnTerminate := False;
end;

destructor TPipeReaderThread.Destroy;
begin
  FData.Free;
  inherited Destroy;
end;

procedure TPipeReaderThread.Execute;
var
  Buf: array[0..8191] of Byte;
  N: Integer;
begin
  try
    repeat
      N := FStream.Read(Buf, SizeOf(Buf));
      if N > 0 then
        FData.WriteBuffer(Buf, N);
    until N <= 0;
  except
    on E: Exception do
      ;
  end;
end;

function TPipeReaderThread.CollectedText: string;
var
  Bytes: TByteArray;
  I: Integer;
begin
  SetLength(Bytes, FData.Size);
  if FData.Size > 0 then
  begin
    FData.Position := 0;
    FData.ReadBuffer(Bytes[0], FData.Size);
  end;
  Result := '';
  SetLength(Result, Length(Bytes));
  for I := 0 to High(Bytes) do
    Result[I + 1] := Chr(Bytes[I]);
end;

constructor TPipeWriterThread.Create(AProc: TProcess;
  const Data: TByteArray);
begin
  inherited Create(True);
  FProc := AProc;
  FData := Data;
  FreeOnTerminate := False;
end;

procedure TPipeWriterThread.Execute;
begin
  try
    if Length(FData) > 0 then
      FProc.Input.WriteBuffer(FData[0], Length(FData));
  except
    on E: Exception do
      ;
  end;
  try
    FProc.CloseInput;
  except
    on E: Exception do
      ;
  end;
end;

{ ---- TPopen ---- }

constructor TPopen.Create(const Cmd: TStringArray;
  CaptureStdout: Boolean = True; CaptureStderr: Boolean = True);
var
  P: TProcess;
  I: Integer;
begin
  inherited Create;
  if Length(Cmd) = 0 then
    raise ESubprocessError.Create('no command given');
  FCmd := Cmd;
  FCommunicated := False;
  FHasReturnCode := False;
  FReturnCode := -1;
  P := TProcess.Create(nil);
  FProc := P;
  P.Executable := Cmd[0];
  for I := 1 to High(Cmd) do
    P.Parameters.Add(Cmd[I]);
  P.Options := [poUsePipes, poNoConsole];
  if CaptureStdout then
    P.Options := P.Options + [poStdErrToOutPut];
  { stderr captured separately by default in this adaptation:
    poStdErrToOutPut would merge; we disable merging by not
    setting it when both captures are wanted. }
  if CaptureStdout and CaptureStderr then
    P.Options := P.Options - [poStdErrToOutPut];
  try
    P.Execute;
  except
    on E: EProcess do
    begin
      P.Free;
      FProc := nil;
      {$IFDEF WINDOWS}
      { CPython on Windows: CreateProcess fails with ERROR_FILE_NOT_FOUND
        and the OSError carries no filename. }
      raise ESubprocessError.Create(
        '[WinError 2] The system cannot find the file specified');
      {$ELSE}
      raise ESubprocessError.Create(Format(
        '[Errno 2] No such file or directory: ''%s''',
        [Cmd[0]]));
      {$ENDIF}
    end;
  end;
  FOutThread := nil;
  FErrThread := nil;
  FInThread := nil;
  if CaptureStdout then
  begin
    FOutThread := TPipeReaderThread.Create(P.Output);
    FOutThread.Start;
  end;
  if CaptureStderr then
  begin
    FErrThread := TPipeReaderThread.Create(P.Stderr);
    FErrThread.Start;
  end;
end;

destructor TPopen.Destroy;
var
  P: TProcess;
begin
  P := TProcess(FProc);
  if Assigned(P) then
  begin
    if P.Running then
    begin
      {$IFDEF UNIX}
      {$IFDEF UNIX}
      BaseUnix.FpKill(P.ProcessID, 15);
      {$ELSE}
      P.Terminate(15);
      {$ENDIF}
      {$ELSE}
      P.Terminate(0);
      {$ENDIF}
      P.WaitOnExit(2000);
    end;
    if Assigned(FOutThread) then
    begin
      FOutThread.WaitFor;
      FOutThread.Free;
    end;
    if Assigned(FErrThread) then
    begin
      FErrThread.WaitFor;
      FErrThread.Free;
    end;
    if Assigned(FInThread) then
    begin
      FInThread.WaitFor;
      FInThread.Free;
    end;
    P.Free;
    FProc := nil;
  end;
  inherited Destroy;
end;

function TPopen.RunCommunicate(const Input: string;
  TimeoutSec: Double): Integer;
var
  P: TProcess;
  Deadline, NowMs: QWord;
  Finished: Boolean;
  InData: TByteArray;
begin
  P := TProcess(FProc);
  InData := StrToBytesA(Input);
  FInThread := TPipeWriterThread.Create(P, InData);
  FInThread.Start;
  if TimeoutSec >= 0 then
  begin
    Deadline := GetTickCount64 + QWord(Trunc(TimeoutSec * 1000));
    Finished := P.WaitOnExit(10);
    while not Finished do
    begin
      NowMs := GetTickCount64;
      if NowMs >= Deadline then
      begin
        {$IFDEF UNIX}
        BaseUnix.FpKill(P.ProcessID, 9);
        {$ELSE}
        P.Terminate(9);
        {$ENDIF}
        P.WaitOnExit(5000);
        Break;
      end;
      Sleep(10);
      Finished := P.WaitOnExit(10);
    end;
  end
  else
  begin
    while not P.WaitOnExit(50) do
      Sleep(10);
  end;
  if Assigned(FOutThread) then
    FOutThread.WaitFor;
  if Assigned(FErrThread) then
    FErrThread.WaitFor;
  if Assigned(FInThread) then
    FInThread.WaitFor;
  if Assigned(FOutThread) then
    FCapturedOut := FOutThread.CollectedText
  else
    FCapturedOut := '';
  if Assigned(FErrThread) then
    FCapturedErr := FErrThread.CollectedText
  else
    FCapturedErr := '';
  FReturnCode := P.ExitCode;
  FHasReturnCode := True;
  Result := FReturnCode;
end;

function TPopen.Communicate(const Input: string;
  out Stdout, Stderr: string; TimeoutSec: Double = -1): Integer;
var
  P: TProcess;
  Deadline, NowMs: QWord;
  Finished: Boolean;
begin
  if FCommunicated then
  begin
    Stdout := FCapturedOut;
    Stderr := FCapturedErr;
    Exit(FReturnCode);
  end;
  P := TProcess(FProc);
  FCommunicated := True;
  if TimeoutSec >= 0 then
  begin
    Deadline := GetTickCount64 + QWord(Trunc(TimeoutSec * 1000));
    { Writer thread first so a chatty child cannot deadlock on a
      full pipe while we wait. }
    FInThread := TPipeWriterThread.Create(P, StrToBytesA(Input));
    FInThread.Start;
    Finished := P.WaitOnExit(10);
    while not Finished do
    begin
      NowMs := GetTickCount64;
      if NowMs >= Deadline then
      begin
        {$IFDEF UNIX}
        BaseUnix.FpKill(P.ProcessID, 9);
        {$ELSE}
        P.Terminate(9);
        {$ENDIF}
        P.WaitOnExit(5000);
        if Assigned(FOutThread) then
          FOutThread.WaitFor;
        if Assigned(FErrThread) then
          FErrThread.WaitFor;
        if Assigned(FInThread) then
          FInThread.WaitFor;
        if Assigned(FOutThread) then
          FCapturedOut := FOutThread.CollectedText;
        if Assigned(FErrThread) then
          FCapturedErr := FErrThread.CollectedText;
        FReturnCode := P.ExitCode;
        FHasReturnCode := True;
        raise MakeTimeout(FCmd, TimeoutSec, FCapturedOut, FCapturedErr);
      end;
      Sleep(10);
      Finished := P.WaitOnExit(10);
    end;
    if Assigned(FOutThread) then
      FOutThread.WaitFor;
    if Assigned(FErrThread) then
      FErrThread.WaitFor;
    if Assigned(FInThread) then
      FInThread.WaitFor;
    if Assigned(FOutThread) then
      FCapturedOut := FOutThread.CollectedText;
    if Assigned(FErrThread) then
      FCapturedErr := FErrThread.CollectedText;
    FReturnCode := P.ExitCode;
    FHasReturnCode := True;
  end
  else
  begin
    FReturnCode := RunCommunicate(Input, -1);
  end;
  Stdout := FCapturedOut;
  Stderr := FCapturedErr;
  Result := FReturnCode;
end;

function TPopen.Wait(TimeoutSec: Double = -1): Integer;
var
  P: TProcess;
  Deadline: QWord;
  Finished: Boolean;
begin
  P := TProcess(FProc);
  if TimeoutSec >= 0 then
  begin
    Deadline := GetTickCount64 + QWord(Trunc(TimeoutSec * 1000));
    Finished := P.WaitOnExit(10);
    while not Finished do
    begin
      if GetTickCount64 >= Deadline then
        raise MakeTimeout(FCmd, TimeoutSec, FCapturedOut, FCapturedErr);
      Sleep(10);
      Finished := P.WaitOnExit(10);
    end;
  end
  else
  begin
    while not P.WaitOnExit(50) do
      Sleep(10);
  end;
  FReturnCode := P.ExitCode;
  FHasReturnCode := True;
  Result := FReturnCode;
end;

function TPopen.Poll(out Running: Boolean): Integer;
var
  P: TProcess;
begin
  P := TProcess(FProc);
  Running := P.Running;
  if Running then
    Result := -1
  else
  begin
    FReturnCode := P.ExitCode;
    FHasReturnCode := True;
    Result := FReturnCode;
  end;
end;

procedure TPopen.Terminate;
begin
  {$IFDEF UNIX}
  { SIGTERM, sent directly (see header: TProcess.Terminate
    breaks WaitOnExit on FPC 3.2.2). }
  {$IFDEF UNIX}
  BaseUnix.FpKill(TProcess(FProc).ProcessID, 15);
  {$ELSE}
  TProcess(FProc).Terminate(15);
  {$ENDIF}
  {$ELSE}
  TProcess(FProc).Terminate(0);
  {$ENDIF}
end;

procedure TPopen.Kill;
begin
  {$IFDEF UNIX}
  BaseUnix.FpKill(TProcess(FProc).ProcessID, 9);
  {$ELSE}
  TProcess(FProc).Terminate(9);
  {$ENDIF}
end;

function RunCmd(const Cmd: TStringArray; const Input: string = '';
  TimeoutSec: Double = -1; Check: Boolean = False): TCompletedResult;
var
  P: TPopen;
  OutS, ErrS: string;
  Err: ECalledProcessError;
begin
  P := TPopen.Create(Cmd, True, True);
  try
    try
      Result.ReturnCode := P.Communicate(Input, OutS, ErrS, TimeoutSec);
    except
      on ET: ESubprocessTimeout do
      begin
        ET.Cmd := Cmd;
        ET.TimeoutSec := TimeoutSec;
        ET.StdoutText := P.FCapturedOut;
        ET.StderrText := P.FCapturedErr;
        raise;
      end;
    end;
  finally
    P.Free;
  end;
  Result.Args := Cmd;
  Result.Stdout := OutS;
  Result.Stderr := ErrS;
  if Check and (Result.ReturnCode <> 0) then
  begin
    Err := ECalledProcessError.Create(Format(
      'Command ''%s'' returned non-zero exit status %d.',
      [CmdRepr(Cmd), Result.ReturnCode]));
    Err.ReturnCode := Result.ReturnCode;
    Err.Cmd := Cmd;
    Err.Output := OutS;
    Err.StderrText := ErrS;
    raise Err;
  end;
end;

function CheckOutputCmd(const Cmd: TStringArray;
  const Input: string = ''): string;
var
  R: TCompletedResult;
begin
  R := RunCmd(Cmd, Input, -1, True);
  Result := R.Stdout;
end;

end.
