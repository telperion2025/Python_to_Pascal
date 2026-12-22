program test_Selectors;

{ Golden tests for Select and Selectors: 900 scripted sessions recorded
  from CPython 3.12.13 by src/selectors_goldens.py (see that script for
  the op language). 'B' sessions (SelectSelector bookkeeping, no system
  call) run on every host; 'U' sessions (pipes, select, poll, epoll)
  run on Linux. A host check drives each selector over a real pipe. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Select, Selectors
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

{$I selectors_goldens.inc}

const
  SCRATCH = '/tmp/selgold';

type
  TNameFd = record
    Name: string;
    Fd: Integer;
  end;

var
  Names: array of TNameFd;       { name -> fd }
  Latest: array of TNameFd;      { fd -> latest name }
  NPipe, NFile: Integer;
  Sel: TBaseSelectorImpl;
  {$IFDEF UNIX}
  Pol: TPollObject;
  {$ENDIF}
  {$IFDEF LINUX}
  Ep: TEpollObject;
  {$ENDIF}

function TSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

procedure SortStrs(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(A[J], T) > 0) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

function JoinStrs(const A: TStringArray; const Sep: string): string;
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

procedure SetName(const N: string; Fd: Integer);
var
  I: Integer;
  Found: Boolean;
begin
  Found := False;
  for I := 0 to High(Names) do
    if Names[I].Name = N then
    begin
      Names[I].Fd := Fd;
      Found := True;
    end;
  if not Found then
  begin
    I := Length(Names);
    SetLength(Names, I + 1);
    Names[I].Name := N;
    Names[I].Fd := Fd;
  end;
  for I := 0 to High(Latest) do
    if Latest[I].Fd = Fd then
    begin
      Latest[I].Name := N;
      Exit;
    end;
  I := Length(Latest);
  SetLength(Latest, I + 1);
  Latest[I].Name := N;
  Latest[I].Fd := Fd;
end;

function Fd(const Tok: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I].Name = Tok then
      Exit(Names[I].Fd);
  Result := StrToInt(Tok);
end;

function NameOf(F: Integer): string;
var
  I: Integer;
begin
  for I := 0 to High(Latest) do
    if Latest[I].Fd = F then
      Exit(Latest[I].Name);
  Result := IntToStr(F);
end;

{ re.sub(r'-?\d+', ...) over a KeyError message }
function SubstFds(const S: string): string;
var
  I, J: Integer;
  Tok: string;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] in ['0'..'9']) or ((S[I] = '-') and (I < Length(S)) and
      (S[I + 1] in ['0'..'9'])) then
    begin
      J := I + 1;
      while (J <= Length(S)) and (S[J] in ['0'..'9']) do
        Inc(J);
      Tok := Copy(S, I, J - I);
      if Tok[1] = '-' then
        Result := Result + Tok
      else
        Result := Result + NameOf(StrToInt(Tok));
      I := J;
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function DataOf(const Tok: string): Pointer;
begin
  if Tok = '-' then
    Result := nil
  else
    Result := Pointer(PtrInt(StrToInt(Tok)));
end;

function KeyOut(const K: TSelectorKey): string;
var
  D: string;
begin
  if K.Data = nil then
    D := '-'
  else
    D := IntToStr(PtrInt(K.Data));
  Result := Format('%s %d %s', [NameOf(K.Fd), K.Events, D]);
end;

function PyFloat(const S: string): Double;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := StrToFloat(S, FS);
end;

function SelOps(const A: TStringArray): string;
var
  K: string;
  M: TSelectorMapping;
  Keys: TIntArray;
  Strs: TStringArray;
  R: TSelectorReadyArray;
  I: Integer;
begin
  K := A[0];
  if K = 'sel' then
  begin
    if Sel <> nil then
    begin
      Sel.Close;
      FreeAndNil(Sel);
    end;
    if A[1] = 'select' then
      Sel := TSelectSelector.Create
    {$IFDEF UNIX}
    else if A[1] = 'poll' then
      Sel := TPollSelector.Create
    {$ENDIF}
    {$IFDEF LINUX}
    else if A[1] = 'epoll' then
      Sel := TEpollSelector.Create
    {$ENDIF}
    else
      Sel := TDefaultSelector.Create;
    Exit(Copy(Sel.ClassName, 2, MaxInt));
  end;
  if K = 'reg' then
    Exit(KeyOut(Sel.RegisterFd(Fd(A[1]), StrToInt(A[2]), DataOf(A[3]))));
  if K = 'unreg' then
    Exit(KeyOut(Sel.Unregister(Fd(A[1]))));
  if K = 'mod' then
    Exit(KeyOut(Sel.Modify(Fd(A[1]), StrToInt(A[2]), DataOf(A[3]))));
  if K = 'getkey' then
    Exit(KeyOut(Sel.GetKey(Fd(A[1]))));
  M := Sel.GetMap;
  if K = 'mapget' then
  begin
    if M = nil then
      Exit('None');
    Exit(KeyOut(M.GetItem(Fd(A[1]))));
  end;
  if K = 'map' then
  begin
    if M = nil then
      Exit('None');
    Keys := M.Keys;
    Strs := nil;
    SetLength(Strs, Length(Keys));
    for I := 0 to High(Keys) do
      Strs[I] := NameOf(Keys[I]);
    SortStrs(Strs);
    Exit(Format('%d [%s]', [M.Count, JoinStrs(Strs, ' ')]));
  end;
  if K = 'inmap' then
  begin
    if M = nil then
      Exit('None');
    if M.Contains(Fd(A[1])) then
      Exit('True')
    else
      Exit('False');
  end;
  if K = 'sselect' then
  begin
    R := Sel.SelectTimeout(PyFloat(A[1]));
    Strs := nil;
    SetLength(Strs, Length(R));
    for I := 0 to High(R) do
      Strs[I] := Format('%s:%d', [NameOf(R[I].Key.Fd), R[I].Events]);
    SortStrs(Strs);
    Exit('[' + JoinStrs(Strs, ' ') + ']');
  end;
  if K = 'sclose' then
  begin
    Sel.Close;
    Exit('ok');
  end;
  raise Exception.Create('unknown op ' + K);
end;

{$IFDEF UNIX}
function FdList(const S: string): TFdArray;
var
  T: TStringArray;
  I, N: Integer;
begin
  Result := nil;
  T := TSplit(S, ',');
  N := 0;
  for I := 0 to High(T) do
    if T[I] <> '' then
    begin
      SetLength(Result, N + 1);
      Result[N] := Fd(T[I]);
      Inc(N);
    end;
end;

function NameList(const A: TFdArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + NameOf(A[I]);
  end;
end;

function PollOut(const R: TPollResultArray; Sorted: Boolean): string;
var
  Strs: TStringArray;
  I: Integer;
begin
  Strs := nil;
  SetLength(Strs, Length(R));
  for I := 0 to High(R) do
    Strs[I] := Format('%s:%d', [NameOf(R[I].Fd), R[I].Events]);
  if Sorted then
    SortStrs(Strs);
  Result := '[' + JoinStrs(Strs, ' ') + ']';
end;

function FdOps(const A: TStringArray; out Done: Boolean): string;
var
  K, N: string;
  P: TFilDes;
  F, R, Total: Integer;
  Buf: array of Byte;
  RR, WR, XR: TFdArray;
begin
  Done := True;
  Result := 'ok';
  K := A[0];
  Buf := nil;
  if K = 'pipe' then
  begin
    if FpPipe(P) <> 0 then
      raise SelectOSError(fpgeterrno);
    FpFcntl(P[0], F_SETFL, FpFcntl(P[0], F_GETFL) or O_NONBLOCK);
    FpFcntl(P[1], F_SETFL, FpFcntl(P[1], F_GETFL) or O_NONBLOCK);
    N := 'p' + IntToStr(NPipe);
    Inc(NPipe);
    SetName(N + '.r', P[0]);
    SetName(N + '.w', P[1]);
  end
  else if K = 'regfile' then
  begin
    N := 'f' + IntToStr(NFile);
    Inc(NFile);
    F := FpOpen(SCRATCH + '/' + N, O_RDWR or O_CREAT or O_TRUNC, &600);
    if F < 0 then
      raise SelectOSError(fpgeterrno);
    SetName(N, F);
  end
  else if K = 'write' then
  begin
    SetLength(Buf, StrToInt(A[2]));
    FillChar(Buf[0], Length(Buf), Ord('x'));
    R := FpWrite(Fd(A[1]), Buf[0], Length(Buf));
    if R < 0 then
      raise SelectOSError(fpgeterrno);
    Result := IntToStr(R);
  end
  else if K = 'read' then
  begin
    SetLength(Buf, StrToInt(A[2]));
    R := FpRead(Fd(A[1]), Buf[0], Length(Buf));
    if R < 0 then
      raise SelectOSError(fpgeterrno);
    Result := IntToStr(R);
  end
  else if K = 'fill' then
  begin
    SetLength(Buf, 4096);
    FillChar(Buf[0], 4096, Ord('y'));
    Total := 0;
    repeat
      R := FpWrite(Fd(A[1]), Buf[0], 4096);
      if R < 0 then
      begin
        if fpgeterrno = ESysEAGAIN then
          Break;
        raise SelectOSError(fpgeterrno);
      end;
      Inc(Total, R);
    until False;
    Result := IntToStr(Total);
  end
  else if K = 'drain' then
  begin
    SetLength(Buf, 65536);
    Total := 0;
    repeat
      R := FpRead(Fd(A[1]), Buf[0], 65536);
      if R < 0 then
      begin
        if fpgeterrno = ESysEAGAIN then
          Break;
        raise SelectOSError(fpgeterrno);
      end;
      if R = 0 then
        Break;
      Inc(Total, R);
    until False;
    Result := IntToStr(Total);
  end
  else if K = 'close' then
  begin
    if FpClose(Fd(A[1])) <> 0 then
      raise SelectOSError(fpgeterrno);
  end
  else if K = 'select' then
  begin
    if A[4] = 'None' then
      SelectFds(FdList(A[1]), FdList(A[2]), FdList(A[3]), 0, False,
        RR, WR, XR)
    else
      SelectFds(FdList(A[1]), FdList(A[2]), FdList(A[3]), PyFloat(A[4]),
        True, RR, WR, XR);
    Result := NameList(RR) + '|' + NameList(WR) + '|' + NameList(XR);
  end
  else if K = 'pnew' then
  begin
    FreeAndNil(Pol);
    Pol := TPollObject.Create;
  end
  else if K = 'preg' then
  begin
    if Length(A) > 2 then
      Pol.RegisterFd(Fd(A[1]), StrToInt64(A[2]))
    else
      Pol.RegisterFd(Fd(A[1]));
  end
  else if K = 'pmod' then
    Pol.Modify(Fd(A[1]), StrToInt64(A[2]))
  else if K = 'punreg' then
    Pol.Unregister(Fd(A[1]))
  else if K = 'ppoll' then
  begin
    if A[1] = 'None' then
      Result := PollOut(Pol.PollNone, False)
    else
      Result := PollOut(Pol.Poll(PyFloat(A[1])), False);
  end
  {$IFDEF LINUX}
  else if K = 'enew' then
  begin
    FreeAndNil(Ep);
    if Length(A) > 1 then
    begin
      try
        Ep := TEpollObject.Create(StrToInt(A[1]), StrToInt(A[2]));
      except
        { keep the session going on a default epoll }
        Ep := TEpollObject.Create;
        raise;
      end;
    end
    else
      Ep := TEpollObject.Create;
  end
  else if K = 'ereg' then
  begin
    if Length(A) > 2 then
      Ep.RegisterFd(Fd(A[1]), StrToInt64(A[2]))
    else
      Ep.RegisterFd(Fd(A[1]));
  end
  else if K = 'emod' then
    Ep.Modify(Fd(A[1]), StrToInt64(A[2]))
  else if K = 'eunreg' then
    Ep.Unregister(Fd(A[1]))
  else if K = 'epoll' then
    Result := PollOut(Ep.Poll(PyFloat(A[1]), True, StrToInt(A[2])), True)
  else if K = 'eclose' then
    Ep.Close
  else if K = 'eclosed' then
  begin
    if Ep.Closed then
      Result := 'True'
    else
      Result := 'False';
  end
  {$ENDIF}
  else
    Done := False;
end;
{$ENDIF}

function Run(const A: TStringArray): string;
{$IFDEF UNIX}
var
  Done: Boolean;
{$ENDIF}
begin
  try
    if A[0] = 'reset' then
      Exit('ok');
    {$IFDEF UNIX}
    Result := FdOps(A, Done);
    if Done then
      Exit;
    {$ENDIF}
    Result := SelOps(A);
  except
    on E: ESelectorError do
      if E.PyName = 'KeyError' then
        Result := 'ERR KeyError ' + SubstFds(E.Message)
      else
        Result := 'ERR ' + E.PyName + ' ' + E.Message;
    on E: ESelectError do
      if E.PyName = 'KeyError' then
        Result := 'ERR KeyError ' + SubstFds(E.Message)
      else
        Result := 'ERR ' + E.PyName + ' ' + E.Message;
    on E: Exception do
    begin
      WriteLn('UNEXPECTED ', E.ClassName, ' in op [',
        JoinStrs(A, ' '), ']: ', E.Message);
      raise;
    end;
  end;
end;

procedure Cleanup;
var
  I: Integer;
begin
  if Sel <> nil then
  begin
    Sel.Close;
    FreeAndNil(Sel);
  end;
  {$IFDEF UNIX}
  FreeAndNil(Pol);
  {$ENDIF}
  {$IFDEF LINUX}
  FreeAndNil(Ep);
  {$ENDIF}
  {$IFDEF UNIX}
  for I := 0 to High(Latest) do
    FpClose(Latest[I].Fd);
  {$ENDIF}
  Names := nil;
  Latest := nil;
  NPipe := 0;
  NFile := 0;
  I := 0;
end;

procedure TestGoldens;
var
  C, J, Ran: Integer;
  Ops, Exp, Got: TStringArray;
  Unix: Boolean;
begin
  Ran := 0;
  {$IFDEF UNIX}
  FpMkdir(SCRATCH, &700);
  {$ENDIF}
  for C := 0 to SlGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('SLCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('SLCASE')) then
      Continue;
    Ops := TSplit(SlGoldenOps[C], #2);
    Unix := TSplit(Ops[0], #1)[1] = 'U';
    {$IFNDEF LINUX}
    if Unix then
      Continue;
    {$ENDIF}
    Inc(Ran);
    Exp := TSplit(SlGoldenExpected[C], #2);
    Got := nil;
    SetLength(Got, Length(Ops));
    for J := 0 to High(Ops) do
      Got[J] := Run(TSplit(Ops[J], #1));
    Cleanup;
    for J := 0 to High(Ops) do
      if (J > High(Exp)) or (Got[J] <> Exp[J]) then
      begin
        if J <= High(Exp) then
          CheckStr(Exp[J], Got[J], Format('golden %d op %d [%s]',
            [C, J, StringReplace(Ops[J], #1, ' ', [rfReplaceAll])]))
        else
          Check(False, Format('golden %d op %d: no expected value', [C, J]));
        Break;
      end
      else
        Check(True, '');
  end;
  {$IFDEF UNIX}
  DeleteFile(SCRATCH + '/f0');
  DeleteFile(SCRATCH + '/f1');
  RemoveDir(SCRATCH);
  {$ENDIF}
  if Unix then ;
  WriteLn('golden cases run: ', Ran);
end;

{$IFDEF UNIX}
procedure HostCheck(S: TBaseSelectorImpl; const What: string);
var
  P: TFilDes;
  R: TSelectorReadyArray;
  B: Byte;
begin
  FpPipe(P);
  S.RegisterFd(P[0], EVENT_READ, Pointer(7));
  S.RegisterFd(P[1], EVENT_WRITE);
  { timeouts past 2**31 ns return at once because the write end is
    ready (Math.Ceil wrapped 3 s to a negative count) }
  R := S.SelectTimeout(3.0);
  CheckInt(1, Length(R), What + ' 3 s timeout, write end ready');
  R := S.SelectTimeout(1e5);
  CheckInt(1, Length(R), What + ' long timeout, write end ready');
  R := S.SelectTimeout(0);
  CheckInt(1, Length(R), What + ' only the write end is ready');
  if Length(R) = 1 then
    CheckInt(P[1], R[0].Key.Fd, What + ' write end');
  S.Unregister(P[1]);
  B := 65;
  FpWrite(P[1], B, 1);
  R := S.SelectNone;
  CheckInt(1, Length(R), What + ' read end ready');
  if Length(R) = 1 then
  begin
    CheckInt(EVENT_READ, R[0].Events, What + ' read event');
    Check(R[0].Key.Data = Pointer(7), What + ' data');
  end;
  S.Modify(P[0], EVENT_READ or EVENT_WRITE);
  CheckInt(3, S.GetKey(P[0]).Events, What + ' modify');
  S.Close;
  Check(S.GetMap = nil, What + ' closed map');
  S.Free;
  FpClose(P[0]);
  FpClose(P[1]);
end;
{$ENDIF}

procedure TestHost;
var
  S: TSelectSelector;
  R: TSelectorReadyArray;
begin
  S := TSelectSelector.Create;
  S.RegisterFd(5, EVENT_READ, nil);
  CheckInt(1, S.GetMap.Count, 'select selector map');
  S.Unregister(5);
  R := S.SelectTimeout(0.001);
  CheckInt(0, Length(R), 'empty select');
  S.Free;
  {$IFDEF UNIX}
  HostCheck(TSelectSelector.Create, 'select');
  HostCheck(TPollSelector.Create, 'poll');
  {$ENDIF}
  {$IFDEF LINUX}
  HostCheck(TEpollSelector.Create, 'epoll');
  {$ENDIF}
  {$IFDEF UNIX}
  HostCheck(TDefaultSelector.Create, 'default');
  {$ENDIF}
end;

begin
  {$IFDEF UNIX}
  FpSignal(SIGPIPE, SignalHandler(SIG_IGN));
  {$ENDIF}
  TestGoldens;
  TestHost;
  Halt(TestFinish);
end.
