program test_lisa_heap;

{ Console test runner for the lisa_heap unit (Lisa Pascal dialect).
  Golden orderings mirror CPython heapq behaviour (see FPC Heap
  unit tests). NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_heap;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: lisa_Buffer;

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

  lisa_ClearBuffer(B);
  Check(lisa_Heappush(B, 5.0), 'push 5');
  Check(lisa_Heappush(B, 3.0), 'push 3');
  Check(lisa_Heappush(B, 8.0), 'push 8');
  Check(lisa_Heappush(B, 1.0), 'push 1');
  Check(B.Count = 4, 'count after pushes');
  Check(B.Data[0] = 1.0, 'heap root is minimum golden');
  Check(lisa_Heappop(B) = 1.0, 'pop 1 golden');
  Check(lisa_Heappop(B) = 3.0, 'pop 3 golden');
  Check(lisa_Heappop(B) = 5.0, 'pop 5 golden');
  Check(lisa_Heappop(B) = 8.0, 'pop 8 golden');
  Check(lisa_Heappop(B) = 0.0, 'pop empty returns 0');
  Check(lisa_LastError = lisa_ErrEmpty, 'pop empty error code');

  Check(lisa_Heappushpop(B, 7.0) = 7.0, 'pushpop empty returns item');
  Check(B.Count = 0, 'pushpop empty leaves heap empty');
  lisa_Heappush(B, 4.0);
  Check(lisa_Heappushpop(B, 9.0) = 4.0, 'pushpop replaces larger root');
  Check(B.Data[0] = 9.0, 'pushpop root updated');

  Check(lisa_Heapreplace(B, 2.0) = 9.0, 'heapreplace returns old root');
  Check(B.Data[0] = 2.0, 'heapreplace new root');
  lisa_ClearBuffer(B);
  Check(lisa_Heapreplace(B, 1.0) = 0.0, 'heapreplace empty returns 0');
  Check(lisa_LastError = lisa_ErrEmpty, 'heapreplace empty error code');

  { Heapify then drain in sorted order }
  lisa_ClearBuffer(B);
  B.Data[0] := 5.0;
  B.Data[1] := 3.0;
  B.Data[2] := 8.0;
  B.Data[3] := 1.0;
  B.Data[4] := 3.0;
  B.Count := 5;
  lisa_Heapify(B);
  Check(lisa_Heappop(B) = 1.0, 'heapify pop 1 golden');
  Check(lisa_Heappop(B) = 3.0, 'heapify pop 3 golden');
  Check(lisa_Heappop(B) = 3.0, 'heapify pop 3 dup golden');
  Check(lisa_Heappop(B) = 5.0, 'heapify pop 5 golden');
  Check(lisa_Heappop(B) = 8.0, 'heapify pop 8 golden');

  { Max-heap variants drain in descending order }
  lisa_ClearBuffer(B);
  B.Data[0] := 5.0;
  B.Data[1] := 3.0;
  B.Data[2] := 8.0;
  B.Data[3] := 1.0;
  B.Count := 4;
  lisa_HeapifyMax(B);
  Check(lisa_HeappopMax(B) = 8.0, 'max pop 8 golden');
  Check(lisa_HeapreplaceMax(B, 10.0) = 5.0,
    'max replace returns old root golden');
  Check(lisa_HeappopMax(B) = 10.0, 'max pop 10 golden');
  Check(lisa_HeappopMax(B) = 3.0, 'max pop 3 golden');
  Check(lisa_HeappopMax(B) = 1.0, 'max pop 1 golden');
  Check(lisa_HeappopMax(B) = 0.0, 'max pop empty returns 0');
  Check(lisa_LastError = lisa_ErrEmpty, 'max pop empty error code');

  { Buffer full }
  lisa_ClearBuffer(B);
  B.Count := lisa_MaxElements;
  Check(not lisa_Heappush(B, 1.0), 'push into full buffer fails');
  Check(lisa_LastError = lisa_ErrBufferFull, 'buffer full error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
