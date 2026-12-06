program test_lisa_arrayx;

{ Console test runner for the lisa_arrayx unit (Lisa Pascal).
  Goldens mirror CPython array behaviour (see FPC ArrayX tests).
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_arrayx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A: lisa_ArrayBuf;
  Raw: lisa_RawBytes;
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

  Check(lisa_ArrayItemSize('b') = 1, 'itemsize b golden');
  Check(lisa_ArrayItemSize('h') = 2, 'itemsize h golden');
  Check(lisa_ArrayItemSize('i') = 4, 'itemsize i golden');
  Check(lisa_ArrayItemSize('l') = 4, 'itemsize l subset golden');
  Check(lisa_ArrayItemSize('q') = 8, 'itemsize q golden');
  Check(lisa_ArrayItemSize('f') = 4, 'itemsize f golden');
  Check(lisa_ArrayItemSize('d') = 8, 'itemsize d golden');
  Check(lisa_ArrayItemSize('z') = 0, 'itemsize bad golden');
  Check(not lisa_ArrayInit(A, 'z'), 'init bad code fails');
  Check(lisa_ALastError = lisa_AErrBadCode, 'bad code error');

  Check(lisa_ArrayInit(A, 'i'), 'init i ok');
  Check(lisa_ArrayAppendInt(A, 1), 'append 1');
  Check(lisa_ArrayAppendInt(A, 2), 'append 2');
  Check(lisa_ArrayAppendInt(A, 3), 'append 3');
  Check(lisa_ArrayLength(A) = 3, 'length golden');
  Check(lisa_ArrayGetInt(A, 1, IV) and (IV = 2), 'get golden');
  Check(lisa_ArrayGetInt(A, -1, IV) and (IV = 3), 'get negative index golden');
  Check(lisa_ArraySetInt(A, 1, 20), 'set golden');
  Check(lisa_ArrayGetInt(A, 1, IV) and (IV = 20), 'get after set golden');
  Check(lisa_ArrayPopInt(A, IV) and (IV = 3), 'pop golden');
  Check(lisa_ArrayLength(A) = 2, 'length after pop golden');
  Check(not lisa_ArrayGetInt(A, 5, IV), 'get out of range fails');
  Check(lisa_ALastError = lisa_AErrIndex, 'index error code');

  { Bytes: [1,0,0,0, 20,0,0,0] little-endian }
  lisa_ArrayToBytes(A, Raw);
  Check(Raw.Count = 8, 'tobytes count golden');
  Check((Raw.Data[0] = 1) and (Raw.Data[4] = 20) and
    (Raw.Data[1] = 0), 'tobytes bytes golden');

  { FromBytes round trip }
  Check(lisa_ArrayFromBytes(A, 'i', Raw), 'frombytes ok');
  Check(lisa_ArrayLength(A) = 2, 'frombytes length golden');
  Raw.Count := 3;
  Check(not lisa_ArrayFromBytes(A, 'i', Raw), 'frombytes ragged fails');
  Check(lisa_ALastError = lisa_AErrMultiple, 'multiple error code');

  { Range and kind checks }
  Check(lisa_ArrayInit(A, 'b'), 'init b ok');
  Check(not lisa_ArrayAppendInt(A, 128), 'append b range fails');
  Check(lisa_ALastError = lisa_AErrRange, 'range error code');
  Check(lisa_ArrayAppendInt(A, -128), 'append b min ok');
  Check(lisa_ArrayGetInt(A, 0, IV) and (IV = -128), 'get b min golden');
  Check(not lisa_ArrayAppendUInt(A, 1), 'kind mismatch fails');
  Check(lisa_ALastError = lisa_AErrKind, 'kind error code');

  Check(lisa_ArrayInit(A, 'B'), 'init B ok');
  Check(lisa_ArrayAppendUInt(A, 255), 'append B max ok');
  Check(not lisa_ArrayAppendUInt(A, 256), 'append B overflow fails');
  Check(lisa_ArrayGetUInt(A, 0, UV) and (UV = 255), 'get B golden');

  Check(lisa_ArrayInit(A, 'd'), 'init d ok');
  Check(lisa_ArrayAppendDouble(A, 1.5), 'append double ok');
  Check(lisa_ArrayGetDouble(A, 0, DV) and (DV = 1.5), 'get double golden');
  Check(lisa_ArraySetDouble(A, 0, -2.5), 'set double ok');
  Check(lisa_ArrayPopDouble(A, DV) and (DV = -2.5), 'pop double golden');
  Check(not lisa_ArrayPopDouble(A, DV), 'pop empty fails');
  Check(lisa_ALastError = lisa_AErrEmpty, 'empty error code');

  Check(lisa_ArrayInit(A, 'f'), 'init f ok');
  Check(lisa_ArrayAppendDouble(A, 1.5), 'append f ok');
  Check(lisa_ArrayGetDouble(A, 0, DV) and (DV = 1.5), 'get f golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
