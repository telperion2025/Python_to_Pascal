program test_tp_arrayx;

{ Console test runner for the tp_arrayx unit (Turbo Pascal).
  Goldens mirror CPython array behaviour (see FPC ArrayX tests).
  Build: fpc test_tp_arrayx.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_arrayx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A: tp_ArrayBuf;
  Raw: tp_RawBytes;
  IV: Int64;
  UV: UInt64;
  DV: Double;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(tp_ArrayItemSize('b') = 1, 'itemsize b golden');
  Check(tp_ArrayItemSize('h') = 2, 'itemsize h golden');
  Check(tp_ArrayItemSize('i') = 4, 'itemsize i golden');
  Check(tp_ArrayItemSize('l') = 4, 'itemsize l subset golden');
  Check(tp_ArrayItemSize('q') = 8, 'itemsize q golden');
  Check(tp_ArrayItemSize('f') = 4, 'itemsize f golden');
  Check(tp_ArrayItemSize('d') = 8, 'itemsize d golden');
  Check(tp_ArrayItemSize('z') = 0, 'itemsize bad golden');
  Check(not tp_ArrayInit(A, 'z'), 'init bad code fails');
  Check(tp_ALastError = tp_AErrBadCode, 'bad code error');

  Check(tp_ArrayInit(A, 'i'), 'init i ok');
  Check(tp_ArrayAppendInt(A, 1), 'append 1');
  Check(tp_ArrayAppendInt(A, 2), 'append 2');
  Check(tp_ArrayAppendInt(A, 3), 'append 3');
  Check(tp_ArrayLength(A) = 3, 'length golden');
  Check(tp_ArrayGetInt(A, 1, IV) and (IV = 2), 'get golden');
  Check(tp_ArrayGetInt(A, -1, IV) and (IV = 3), 'get negative index golden');
  Check(tp_ArraySetInt(A, 1, 20), 'set golden');
  Check(tp_ArrayGetInt(A, 1, IV) and (IV = 20), 'get after set golden');
  Check(tp_ArrayPopInt(A, IV) and (IV = 3), 'pop golden');
  Check(tp_ArrayLength(A) = 2, 'length after pop golden');
  Check(not tp_ArrayGetInt(A, 5, IV), 'get out of range fails');
  Check(tp_ALastError = tp_AErrIndex, 'index error code');

  { Bytes: [1,0,0,0, 20,0,0,0] little-endian }
  tp_ArrayToBytes(A, Raw);
  Check(Raw.Count = 8, 'tobytes count golden');
  Check((Raw.Data[0] = 1) and (Raw.Data[4] = 20) and
    (Raw.Data[1] = 0), 'tobytes bytes golden');

  { FromBytes round trip }
  Check(tp_ArrayFromBytes(A, 'i', Raw), 'frombytes ok');
  Check(tp_ArrayLength(A) = 2, 'frombytes length golden');
  Raw.Count := 3;
  Check(not tp_ArrayFromBytes(A, 'i', Raw), 'frombytes ragged fails');
  Check(tp_ALastError = tp_AErrMultiple, 'multiple error code');

  { Range and kind checks }
  Check(tp_ArrayInit(A, 'b'), 'init b ok');
  Check(not tp_ArrayAppendInt(A, 128), 'append b range fails');
  Check(tp_ALastError = tp_AErrRange, 'range error code');
  Check(tp_ArrayAppendInt(A, -128), 'append b min ok');
  Check(tp_ArrayGetInt(A, 0, IV) and (IV = -128), 'get b min golden');
  Check(not tp_ArrayAppendUInt(A, 1), 'kind mismatch fails');
  Check(tp_ALastError = tp_AErrKind, 'kind error code');

  Check(tp_ArrayInit(A, 'B'), 'init B ok');
  Check(tp_ArrayAppendUInt(A, 255), 'append B max ok');
  Check(not tp_ArrayAppendUInt(A, 256), 'append B overflow fails');
  Check(tp_ArrayGetUInt(A, 0, UV) and (UV = 255), 'get B golden');

  Check(tp_ArrayInit(A, 'd'), 'init d ok');
  Check(tp_ArrayAppendDouble(A, 1.5), 'append double ok');
  Check(tp_ArrayGetDouble(A, 0, DV) and (DV = 1.5), 'get double golden');
  Check(tp_ArraySetDouble(A, 0, -2.5), 'set double ok');
  Check(tp_ArrayPopDouble(A, DV) and (DV = -2.5), 'pop double golden');
  Check(not tp_ArrayPopDouble(A, DV), 'pop empty fails');
  Check(tp_ALastError = tp_AErrEmpty, 'empty error code');

  Check(tp_ArrayInit(A, 'f'), 'init f ok');
  Check(tp_ArrayAppendDouble(A, 1.5), 'append f ok');
  Check(tp_ArrayGetDouble(A, 0, DV) and (DV = 1.5), 'get f golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
