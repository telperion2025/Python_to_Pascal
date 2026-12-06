program test_mac_streamx;

{ Console test runner for the mac_streamx unit (Macintosh Pascal dialect).
  Goldens mirror the FPC StreamX unit behaviour.
  Build: fpc test_mac_streamx.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_streamx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: mac_StreamBuffer;
  V: Byte;
  S: mac_ShortString;
  N: Integer;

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

  mac_StreamInit(B);
  Check(mac_StreamAvailable(B) = 0, 'init empty');
  Check(not mac_StreamReadByte(B, V), 'read empty is EOF');
  Check(not mac_StreamPeekByte(B, V), 'peek empty is EOF');

  Check(mac_StreamWriteString(B, 'hello'), 'write string');
  Check(mac_StreamAvailable(B) = 5, 'available after write');
  Check(mac_StreamPeekByte(B, V) and (V = 104), 'peek first byte');
  Check(mac_StreamAvailable(B) = 5, 'peek does not consume');
  Check(mac_StreamReadByte(B, V) and (V = 104), 'read first byte');
  N := mac_StreamReadString(B, 2, S);
  Check((N = 2) and (S = 'el'), 'read string partial');
  Check(mac_StreamWriteByte(B, 33), 'write exclamation byte');
  N := mac_StreamReadString(B, 10, S);
  Check((N = 3) and (S = 'lo!'), 'read to EOF clamps');
  Check(not mac_StreamReadByte(B, V), 'EOF after drain');

  mac_StreamClear(B);
  mac_StreamWriteByte(B, 0);
  mac_StreamWriteByte(B, 255);
  mac_StreamWriteByte(B, 7);
  mac_StreamReadByte(B, V);
  mac_StreamCompact(B);
  Check(mac_StreamTotalLength(B) = 2, 'compact keeps unread bytes');
  Check(mac_StreamReadByte(B, V) and (V = 255), 'compact first byte');
  Check(mac_StreamReadByte(B, V) and (V = 7), 'compact second byte');
  mac_StreamClear(B);
  Check(mac_StreamAvailable(B) = 0, 'clear empties');

  B.Count := mac_MaxBytes;
  Check(not mac_StreamWriteByte(B, 65), 'write past capacity fails');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
