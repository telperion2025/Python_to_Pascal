program test_Selectors;

{ Console test runner for Selectors. Behaviour mirrors
  CPython 3.12 selectors/select probed 2026-12-12.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, BaseUnix, Selectors;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Sel: TPollSelector;
  Pol: TPollObject;
  Key: TSelectorKey;
  Events: TSelectorEventArray;
  Polled: TPollEventArray;
  FdArr: array[0..1] of Integer;
  R, W: Integer;
  RList, WList, XList: TIntArray;
  Dummy: Pointer;
  Sentinel: TObject;
  DrainByte: Byte;
  XCh: Char;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False; EMsg := ''; EClass := '';
end;

begin
  PassCount := 0;
  FailCount := 0;
  Sentinel := TObject.Create;
  Dummy := Pointer(Sentinel);
  if FpPipe(FdArr) <> 0 then
  begin
    WriteLn('FAIL: pipe creation');
    Halt(1);
  end;
  R := FdArr[0];
  W := FdArr[1];

  Sel := TPollSelector.Create;
  Key := Sel.RegisterFd(R, EVENT_READ, Dummy);
  Check(Key.Fd = R, 'register fd golden');
  Check(Key.Events = EVENT_READ, 'register events golden');
  Check(Key.Data = Dummy, 'register data golden');
  Check(Sel.Count = 1, 'count golden');
  Check(Sel.GetKey(R).Fd = R, 'get_key golden');
  Check(Length(Sel.GetMap) = 1, 'get_map golden');

  { duplicate registration }
  ResetCatch;
  try Sel.RegisterFd(R, EVENT_READ);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'dup raises golden');
  CheckStr('ESelectorKeyError', EClass, 'dup class golden');
  CheckStr(IntToStr(R) + ' (FD ' + IntToStr(R) +
    ') is already registered', EMsg, 'dup msg golden');

  { nothing ready }
  Events := Sel.SelectNow;
  Check(Length(Events) = 0, 'select empty golden');

  { write a byte -> readable }
  XCh := 'x';
  FpWrite(W, XCh, 1);
  Events := Sel.SelectNow;
  Check((Length(Events) = 1) and (Events[0].Key.Fd = R) and
    (Events[0].Events = EVENT_READ), 'select ready golden');
  Check(Events[0].Key.Data = Dummy, 'select data golden');

  { drain }
  FpRead(R, DrainByte, 1);
  Sel.SelectNow;

  { invalid events / fd }
  ResetCatch;
  try Sel.RegisterFd(W, 0);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('ESelectorValueError', EClass, 'bad events class golden');
  CheckStr('Invalid events: 0', EMsg, 'bad events msg golden');
  ResetCatch;
  try Sel.RegisterFd(-1, EVENT_READ);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Invalid file descriptor: -1', EMsg, 'bad fd msg golden');

  { modify data only }
  Key := Sel.Modify(R, EVENT_READ, nil);
  Check(Key.Data = nil, 'modify data golden');
  Check(Sel.GetKey(R).Data = nil, 'modify data stored golden');

  { modify events }
  Key := Sel.Modify(R, EVENT_READ or EVENT_WRITE, Dummy);
  Check(Key.Events = (EVENT_READ or EVENT_WRITE), 'modify events golden');

  { unregister }
  Key := Sel.Unregister(R);
  Check(Key.Fd = R, 'unregister returns key golden');
  Check(Sel.Count = 0, 'count after unregister golden');
  ResetCatch;
  try Sel.Unregister(R);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr(IntToStr(R) + ' is not registered', EMsg,
    'unregister missing msg golden');
  ResetCatch;
  try Sel.Modify(R, EVENT_READ);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr(IntToStr(R) + ' is not registered', EMsg,
    'modify missing msg golden');
  ResetCatch;
  try Sel.GetKey(R);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr(IntToStr(R) + ' is not registered', EMsg,
    'get_key missing msg golden');

  Sel.Close;
  Check(Length(Sel.GetMap) = 0, 'closed map golden');
  ResetCatch;
  try Sel.GetKey(R);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('ESelectorError', EClass, 'closed get_key class golden');
  CheckStr('Selector is closed', EMsg, 'closed get_key msg golden');
  Sel.Free;

  { select() function }
  XCh := 'y';
  FpWrite(W, XCh, 1);
  Check(SelectFds([R], [W], [], 0, True, RList, WList, XList),
    'selectfns ok golden');
  Check((Length(RList) = 1) and (RList[0] = R), 'selectfns ready golden');
  Check(Length(WList) = 1, 'selectfns writable golden');
  Check(SelectFds([], [], [], 0, True, RList, WList, XList) and
    (Length(RList) = 0), 'select empty golden');
  ResetCatch;
  try SelectFds([R], [], [], -1, True, RList, WList, XList);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('ESelectorValueError', EClass, 'select neg timeout class golden');
  CheckStr('timeout must be non-negative', EMsg,
    'select neg timeout msg golden');

  { poll object }
  Pol := TPollObject.Create;
  Pol.RegisterFd(R, POLLIN);
  Polled := Pol.Poll(0);
  Check((Length(Polled) = 1) and (Polled[0].Fd = R) and
    ((Polled[0].Event and POLLIN) <> 0), 'poll ready golden');
  Pol.Unregister(R);
  Check(Length(Pol.Poll(0)) = 0, 'poll empty golden');
  Pol.Free;

  FpClose(R);
  FpClose(W);
  Sentinel.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
