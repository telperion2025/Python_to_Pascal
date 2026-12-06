program test_tp_streamx;

{ Console test runner for the tp_streamx unit (Turbo Pascal dialect).
  Goldens mirror the FPC StreamX unit behaviour.
  Build: fpc test_tp_streamx.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_streamx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: tp_StreamBuffer;
  V: Byte;
  S: tp_ShortString;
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

  tp_StreamInit(B);
  Check(tp_StreamAvailable(B) = 0, 'init empty');
  Check(not tp_StreamReadByte(B, V), 'read empty is EOF');
  Check(not tp_StreamPeekByte(B, V), 'peek empty is EOF');

  Check(tp_StreamWriteString(B, 'hello'), 'write string');
  Check(tp_StreamAvailable(B) = 5, 'available after write');
  Check(tp_StreamPeekByte(B, V) and (V = 104), 'peek first byte');
  Check(tp_StreamAvailable(B) = 5, 'peek does not consume');
  Check(tp_StreamReadByte(B, V) and (V = 104), 'read first byte');
  N := tp_StreamReadString(B, 2, S);
  Check((N = 2) and (S = 'el'), 'read string partial');
  Check(tp_StreamWriteByte(B, 33), 'write exclamation byte');
  N := tp_StreamReadString(B, 10, S);
  Check((N = 3) and (S = 'lo!'), 'read to EOF clamps');
  Check(not tp_StreamReadByte(B, V), 'EOF after drain');

  tp_StreamClear(B);
  tp_StreamWriteByte(B, 0);
  tp_StreamWriteByte(B, 255);
  tp_StreamWriteByte(B, 7);
  tp_StreamReadByte(B, V);
  tp_StreamCompact(B);
  Check(tp_StreamTotalLength(B) = 2, 'compact keeps unread bytes');
  Check(tp_StreamReadByte(B, V) and (V = 255), 'compact first byte');
  Check(tp_StreamReadByte(B, V) and (V = 7), 'compact second byte');
  tp_StreamClear(B);
  Check(tp_StreamAvailable(B) = 0, 'clear empties');

  B.Count := tp_MaxBytes;
  Check(not tp_StreamWriteByte(B, 65), 'write past capacity fails');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
