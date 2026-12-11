program test_StreamX;

{ Console test runner for the StreamX unit. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, StreamX;

var
  PassCount, FailCount: Integer;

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

procedure CheckBytes(const Expected: array of Byte;
  const Actual: TByteArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

var
  S: TByteStream;
  B: Byte;
  Data: TByteArray;
  Text: string;
  N: Integer;

begin
  PassCount := 0;
  FailCount := 0;

  S := StreamCreate;
  Check(StreamAvailable(S) = 0, 'create empty');
  Check(not StreamReadByte(S, B), 'read empty is EOF');
  Check(not StreamPeekByte(S, B), 'peek empty is EOF');

  StreamWriteString(S, 'hello');
  Check(StreamAvailable(S) = 5, 'available after write');
  Check(StreamPeekByte(S, B) and (B = Ord('h')), 'peek first byte');
  Check(StreamAvailable(S) = 5, 'peek does not consume');
  Check(StreamReadByte(S, B) and (B = Ord('h')), 'read first byte');
  N := StreamPeek(S, 3, Data);
  Check((N = 3) and (Data[0] = Ord('e')) and (Data[2] = Ord('l')),
    'peek 3 bytes');
  N := StreamRead(S, 2, Data);
  Check((N = 2) and (Data[0] = Ord('e')) and (Data[1] = Ord('l')),
    'read 2 bytes');
  StreamWriteByte(S, Ord('!'));
  N := StreamReadString(S, 10, Text);
  Check((N = 3) and (Text = 'lo!'), 'read to EOF clamps');
  Check(not StreamReadByte(S, B), 'EOF after drain');

  SetLength(Data, 3);
  Data[0] := 0;
  Data[1] := 255;
  Data[2] := 7;
  S := StreamFromBytes(Data);
  Check(StreamAvailable(S) = 3, 'frombytes available');
  StreamReadByte(S, B);
  StreamCompact(S);
  CheckBytes([255, 7], StreamToBytes(S), 'compact keeps unread bytes');
  Check(StreamAvailable(S) = 2, 'compact resets cursor');
  StreamClear(S);
  Check(StreamAvailable(S) = 0, 'clear empties');

  StreamWriteBytes(S, Data);
  N := StreamRead(S, 0, Data);
  Check(N = 0, 'read zero bytes');
  N := StreamPeek(S, 100, Data);
  Check(N = 3, 'peek beyond available clamps');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
