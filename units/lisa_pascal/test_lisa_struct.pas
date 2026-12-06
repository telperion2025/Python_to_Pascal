program test_lisa_struct;

{ Console test runner for the lisa_struct unit (Lisa Pascal).
  Goldens were generated from real CPython struct on 2026-12-06.
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_struct;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  Values: lisa_ValueList;
  OutBuf, Data: lisa_ByteBuf;
  NValues: Integer;
  I: Integer;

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

procedure CheckBytes(const Expected: array of Byte; Count: Integer;
  Msg: TMsg);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := OutBuf.Count = Count;
  if Ok then
    for I := 0 to Count - 1 do
      if OutBuf.Data[I] <> Expected[I] then
        Ok := False;
  Check(Ok, Msg);
end;

procedure SetInt(Index: Integer; V: Int64);
begin
  Values[Index].Kind := lisa_VKindInt;
  Values[Index].I := V;
end;

procedure SetUInt(Index: Integer; V: UInt64);
begin
  Values[Index].Kind := lisa_VKindUInt;
  Values[Index].U := V;
end;

procedure SetDouble(Index: Integer; V: Double);
begin
  Values[Index].Kind := lisa_VKindDouble;
  Values[Index].F := V;
end;

procedure SetBytes(Index: Integer; S: string);
begin
  Values[Index].Kind := lisa_VKindBytes;
  Values[Index].S := S;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(lisa_CalcSize('<3h') = 6, 'calcsize 3h golden');
  Check(lisa_CalcSize('<2xB') = 3, 'calcsize pad golden');
  Check(lisa_CalcSize('<8p') = 8, 'calcsize 8p golden');
  Check(lisa_CalcSize('<z') = -1, 'calcsize bad char');
  Check(lisa_LastError = lisa_SErrBadFormat, 'bad format error code');

  SetInt(0, -1);
  Check(lisa_Pack('<i', Values, 1, OutBuf), 'pack <i ok');
  CheckBytes([255, 255, 255, 255], 4, 'pack <i bytes golden');
  Check(lisa_Pack('>i', Values, 1, OutBuf), 'pack >i ok');
  CheckBytes([255, 255, 255, 255], 4, 'pack >i bytes golden');

  SetInt(0, 1);
  SetInt(1, 2);
  SetInt(2, 3);
  Check(lisa_Pack('<3h', Values, 3, OutBuf), 'pack 3h ok');
  CheckBytes([1, 0, 2, 0, 3, 0], 6, 'pack 3h bytes golden');

  SetUInt(0, 70000);
  Check(lisa_Pack('!I', Values, 1, OutBuf), 'pack !I ok');
  CheckBytes([0, 1, 17, 112], 4, 'pack !I bytes golden');

  SetDouble(0, 1.5);
  Check(lisa_Pack('<f', Values, 1, OutBuf), 'pack <f ok');
  CheckBytes([0, 0, 192, 63], 4, 'pack <f bytes golden');
  Check(lisa_Pack('>d', Values, 1, OutBuf), 'pack >d ok');
  CheckBytes([63, 248, 0, 0, 0, 0, 0, 0], 8, 'pack >d bytes golden');

  SetBytes(0, 'hi');
  Check(lisa_Pack('<5s', Values, 1, OutBuf), 'pack 5s ok');
  CheckBytes([104, 105, 0, 0, 0], 5, 'pack 5s bytes golden');
  Check(lisa_Pack('<8p', Values, 1, OutBuf), 'pack 8p ok');
  CheckBytes([2, 104, 105, 0, 0, 0, 0, 0], 8, 'pack 8p bytes golden');

  SetInt(0, 255);
  Check(lisa_Pack('<2xB', Values, 1, OutBuf), 'pack pad ok');
  CheckBytes([0, 0, 255], 3, 'pack pad bytes golden');

  SetInt(0, -1);
  SetInt(1, 255);
  Check(lisa_Pack('<bB', Values, 2, OutBuf), 'pack bB ok');
  CheckBytes([255, 255], 2, 'pack bB bytes golden');

  { Range and count errors }
  SetInt(0, 128);
  Check(not lisa_Pack('<b', Values, 1, OutBuf), 'pack b range fails');
  Check(lisa_LastError = lisa_SErrRange, 'range error code');
  SetInt(0, 1);
  SetInt(1, 2);
  Check(not lisa_Pack('<i', Values, 2, OutBuf), 'pack count fails');
  Check(lisa_LastError = lisa_SErrCount, 'count error code');

  { Unpack }
  SetInt(0, -5);
  SetDouble(1, 2.5);
  Check(lisa_Pack('<i f', Values, 2, OutBuf), 'pack mixed ok');
  Data := OutBuf;
  Check(lisa_Unpack('<i f', Data, 0, Values, NValues), 'unpack ok');
  Check(NValues = 2, 'unpack count golden');
  Check(Values[0].I = -5, 'unpack int golden');
  Check(Values[1].F = 2.5, 'unpack float golden');

  Data.Count := 3;
  Data.Data[0] := 1;
  Data.Data[1] := 2;
  Data.Data[2] := 3;
  Check(lisa_Unpack('>3B', Data, 0, Values, NValues), 'unpack 3B ok');
  Check((Values[0].I = 1) and (Values[2].I = 3), 'unpack 3B golden');
  Check(not lisa_Unpack('>4B', Data, 0, Values, NValues),
    'unpack too small fails');
  Check(lisa_LastError = lisa_SErrTooSmall, 'too small error code');

  { s round-trip keeps padding bytes as in CPython }
  SetBytes(0, 'hi');
  lisa_Pack('<5s', Values, 1, OutBuf);
  Data := OutBuf;
  Check(lisa_Unpack('<5s', Data, 0, Values, NValues), 'unpack 5s ok');
  Check(Length(Values[0].S) = 5, 'unpack 5s length golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
