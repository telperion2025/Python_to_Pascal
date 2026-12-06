program test_lisa_streamx;

{ Console test runner for the lisa_streamx unit (Lisa Pascal dialect).
  Goldens mirror the FPC StreamX unit behaviour.
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_streamx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: lisa_StreamBuffer;
  V: Byte;
  S: lisa_ShortString;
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

  lisa_StreamInit(B);
  Check(lisa_StreamAvailable(B) = 0, 'init empty');
  Check(not lisa_StreamReadByte(B, V), 'read empty is EOF');
  Check(not lisa_StreamPeekByte(B, V), 'peek empty is EOF');

  Check(lisa_StreamWriteString(B, 'hello'), 'write string');
  Check(lisa_StreamAvailable(B) = 5, 'available after write');
  Check(lisa_StreamPeekByte(B, V) and (V = 104), 'peek first byte');
  Check(lisa_StreamAvailable(B) = 5, 'peek does not consume');
  Check(lisa_StreamReadByte(B, V) and (V = 104), 'read first byte');
  N := lisa_StreamReadString(B, 2, S);
  Check((N = 2) and (S = 'el'), 'read string partial');
  Check(lisa_StreamWriteByte(B, 33), 'write exclamation byte');
  N := lisa_StreamReadString(B, 10, S);
  Check((N = 3) and (S = 'lo!'), 'read to EOF clamps');
  Check(not lisa_StreamReadByte(B, V), 'EOF after drain');

  lisa_StreamClear(B);
  lisa_StreamWriteByte(B, 0);
  lisa_StreamWriteByte(B, 255);
  lisa_StreamWriteByte(B, 7);
  lisa_StreamReadByte(B, V);
  lisa_StreamCompact(B);
  Check(lisa_StreamTotalLength(B) = 2, 'compact keeps unread bytes');
  Check(lisa_StreamReadByte(B, V) and (V = 255), 'compact first byte');
  Check(lisa_StreamReadByte(B, V) and (V = 7), 'compact second byte');
  lisa_StreamClear(B);
  Check(lisa_StreamAvailable(B) = 0, 'clear empties');

  B.Count := lisa_MaxBytes;
  Check(not lisa_StreamWriteByte(B, 65), 'write past capacity fails');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
