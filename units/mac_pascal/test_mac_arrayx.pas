program test_mac_arrayx;

{ Console test runner for the mac_arrayx unit (Macintosh Pascal).
  Goldens mirror CPython array behaviour (see FPC ArrayX tests).
  Build: fpc test_mac_arrayx.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_arrayx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A: mac_ArrayBuf;
  Raw: mac_RawBytes;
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

  Check(mac_ArrayItemSize('b') = 1, 'itemsize b golden');
  Check(mac_ArrayItemSize('h') = 2, 'itemsize h golden');
  Check(mac_ArrayItemSize('i') = 4, 'itemsize i golden');
  Check(mac_ArrayItemSize('l') = 4, 'itemsize l subset golden');
  Check(mac_ArrayItemSize('q') = 8, 'itemsize q golden');
  Check(mac_ArrayItemSize('f') = 4, 'itemsize f golden');
  Check(mac_ArrayItemSize('d') = 8, 'itemsize d golden');
  Check(mac_ArrayItemSize('z') = 0, 'itemsize bad golden');
  Check(not mac_ArrayInit(A, 'z'), 'init bad code fails');
  Check(mac_ALastError = mac_AErrBadCode, 'bad code error');

  Check(mac_ArrayInit(A, 'i'), 'init i ok');
  Check(mac_ArrayAppendInt(A, 1), 'append 1');
  Check(mac_ArrayAppendInt(A, 2), 'append 2');
  Check(mac_ArrayAppendInt(A, 3), 'append 3');
  Check(mac_ArrayLength(A) = 3, 'length golden');
  Check(mac_ArrayGetInt(A, 1, IV) and (IV = 2), 'get golden');
  Check(mac_ArrayGetInt(A, -1, IV) and (IV = 3), 'get negative index golden');
  Check(mac_ArraySetInt(A, 1, 20), 'set golden');
  Check(mac_ArrayGetInt(A, 1, IV) and (IV = 20), 'get after set golden');
  Check(mac_ArrayPopInt(A, IV) and (IV = 3), 'pop golden');
  Check(mac_ArrayLength(A) = 2, 'length after pop golden');
  Check(not mac_ArrayGetInt(A, 5, IV), 'get out of range fails');
  Check(mac_ALastError = mac_AErrIndex, 'index error code');

  { Bytes: [1,0,0,0, 20,0,0,0] little-endian }
  mac_ArrayToBytes(A, Raw);
  Check(Raw.Count = 8, 'tobytes count golden');
  Check((Raw.Data[0] = 1) and (Raw.Data[4] = 20) and
    (Raw.Data[1] = 0), 'tobytes bytes golden');

  { FromBytes round trip }
  Check(mac_ArrayFromBytes(A, 'i', Raw), 'frombytes ok');
  Check(mac_ArrayLength(A) = 2, 'frombytes length golden');
  Raw.Count := 3;
  Check(not mac_ArrayFromBytes(A, 'i', Raw), 'frombytes ragged fails');
  Check(mac_ALastError = mac_AErrMultiple, 'multiple error code');

  { Range and kind checks }
  Check(mac_ArrayInit(A, 'b'), 'init b ok');
  Check(not mac_ArrayAppendInt(A, 128), 'append b range fails');
  Check(mac_ALastError = mac_AErrRange, 'range error code');
  Check(mac_ArrayAppendInt(A, -128), 'append b min ok');
  Check(mac_ArrayGetInt(A, 0, IV) and (IV = -128), 'get b min golden');
  Check(not mac_ArrayAppendUInt(A, 1), 'kind mismatch fails');
  Check(mac_ALastError = mac_AErrKind, 'kind error code');

  Check(mac_ArrayInit(A, 'B'), 'init B ok');
  Check(mac_ArrayAppendUInt(A, 255), 'append B max ok');
  Check(not mac_ArrayAppendUInt(A, 256), 'append B overflow fails');
  Check(mac_ArrayGetUInt(A, 0, UV) and (UV = 255), 'get B golden');

  Check(mac_ArrayInit(A, 'd'), 'init d ok');
  Check(mac_ArrayAppendDouble(A, 1.5), 'append double ok');
  Check(mac_ArrayGetDouble(A, 0, DV) and (DV = 1.5), 'get double golden');
  Check(mac_ArraySetDouble(A, 0, -2.5), 'set double ok');
  Check(mac_ArrayPopDouble(A, DV) and (DV = -2.5), 'pop double golden');
  Check(not mac_ArrayPopDouble(A, DV), 'pop empty fails');
  Check(mac_ALastError = mac_AErrEmpty, 'empty error code');

  Check(mac_ArrayInit(A, 'f'), 'init f ok');
  Check(mac_ArrayAppendDouble(A, 1.5), 'append f ok');
  Check(mac_ArrayGetDouble(A, 0, DV) and (DV = 1.5), 'get f golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
