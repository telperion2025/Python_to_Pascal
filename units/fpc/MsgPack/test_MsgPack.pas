program test_MsgPack;

{ Tests of the unit MsgPack against the Python package. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, Json, HashLib, Binascii, MsgPack, TestKit;

procedure CheckValue(const Text, Hex: string);
var
  Data: TByteArray;
begin
  Data := MsgPack.PackB(Json.JsonParse(Text));
  TestKit.CheckStr(Hex, HashLib.BytesToHex(Data), 'packed ' +
    Copy(Text, 1, 30));
  TestKit.CheckStr(Text, Json.JsonDump(MsgPack.UnpackB(Data)), 'unpacked ' +
    Copy(Text, 1, 30));
end;

procedure CheckLong(TextSize: Integer; const Start: string; Size: Integer;
  const Hex: string);
var
  Text, Again: string;
  Value: TJsonValue;
  Data: TByteArray;
  I: Integer;
begin
  { one long text, or a long list of nulls }
  if Start[1] = '"' then
    Value := Json.JsonString(StringOfChar('z', TextSize - 2))
  else
  begin
    Value := Json.JsonArray([]);
    SetLength(Value.Items, TextSize div 6);
    for I := 0 to High(Value.Items) do
      Value.Items[I] := Json.JsonNull;
  end;
  Text := Json.JsonDump(Value);
  TestKit.CheckInt(TextSize, Length(Text), 'the long one');
  Data := MsgPack.PackB(Value);
  TestKit.CheckInt(Size, Length(Data), 'packed long');
  TestKit.CheckStr(Hex, Copy(HashLib.BytesToHex(Copy(Data, 0, 10)), 1, 20),
    'start of the long');
  Again := Json.JsonDump(MsgPack.UnpackB(Data));
  TestKit.Check(Text = Again, 'unpacked long');
end;

procedure CheckError(const Hex, Expected: string);
begin
  try
    MsgPack.UnpackB(Binascii.A2BHex(Hex));
    TestKit.Check(False, 'no error for ' + Hex);
  except
    on E: EMsgPackError do
      TestKit.CheckStr(Expected, E.Message, 'error for ' + Hex);
  end;
end;

procedure CheckTime(Seconds: Int64; Rest: LongWord; const Hex: string);
var
  Writer: TMsgWriter;
  Reader: TMsgReader;
  GotSeconds: Int64;
  GotRest: LongWord;
begin
  Reader := nil;
  Writer := TMsgWriter.Create;
  try
    Writer.WriteTime(Seconds, Rest);
    TestKit.CheckStr(Hex, HashLib.BytesToHex(Writer.Bytes), 'time');
    Reader := TMsgReader.Create(Writer.Bytes);
    TestKit.Check(Reader.Next, 'one item');
    TestKit.Check(Reader.IsTime(GotSeconds, GotRest), 'a time');
    TestKit.Check(Seconds = GotSeconds, 'seconds');
    TestKit.Check(Rest = GotRest, 'nanoseconds');
    TestKit.Check(not Reader.Next, 'the end');
  finally
    Reader.Free;
    Writer.Free;
  end;
end;

procedure CheckExt(Size: Integer; const Hex: string);
var
  Writer: TMsgWriter;
  Reader: TMsgReader;
  Bytes: TByteArray;
begin
  Reader := nil;
  Writer := TMsgWriter.Create;
  try
    Bytes := nil;
    SetLength(Bytes, Size);
    if Size > 0 then
      FillChar(Bytes[0], Size, 'e');
    Writer.WriteArray(2);
    Writer.WriteExt(5, Bytes);
    if Size > 0 then
      FillChar(Bytes[0], Size, 'b');
    Writer.WriteBytes(Bytes);
    TestKit.CheckStr(Hex, HashLib.BytesToHex(Writer.Bytes), 'ext and bytes');
    Reader := TMsgReader.Create(Writer.Bytes);
    Reader.Next;
    TestKit.Check((Reader.Kind = mkArray) and (Reader.Count = 2), 'array');
    Reader.Next;
    TestKit.Check((Reader.Kind = mkExt) and (Reader.ExtCode = 5) and
      (Length(Reader.Bytes) = Size), 'ext');
    Reader.Next;
    TestKit.Check(Reader.Kind = mkBytes, 'bytes');
    TestKit.CheckBytes(Bytes, Reader.Bytes, 'their content');
  finally
    Reader.Free;
    Writer.Free;
  end;
end;

procedure CheckRest;
var
  Writer: TMsgWriter;
  Reader: TMsgReader;
begin
  Reader := nil;
  Writer := TMsgWriter.Create;
  try
    Writer.WriteUInt(QWord($FFFFFFFFFFFFFFFF));
    Writer.WriteSingle(0.5);
    TestKit.CheckStr('cfffffffffffffffffca3f000000',
      HashLib.BytesToHex(Writer.Bytes), 'large, single');
    Reader := TMsgReader.Create(Writer.Bytes);
    Reader.Next;
    TestKit.Check((Reader.Kind = mkUInt) and
      (Reader.UInt = QWord($FFFFFFFFFFFFFFFF)), 'large');
    Reader.Next;
    TestKit.Check((Reader.Kind = mkFloat) and (Reader.Float = 0.5),
      'single');
  finally
    Reader.Free;
    Writer.Free;
  end;
  CheckError('c40161', 'JSON has no bytes; use TMsgReader');
  TestKit.CheckStr('{"a": 2}', Json.JsonDump(MsgPack.UnpackB(
    Binascii.A2BHex('82a16101a16102'))), 'a key twice');
end;

{$I msgpack_goldens.inc}

begin
  AllValues;
  CheckRest;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
