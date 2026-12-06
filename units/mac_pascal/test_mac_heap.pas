program test_mac_heap;

{ Console test runner for the mac_heap unit (Macintosh Pascal dialect).
  Golden orderings mirror CPython heapq behaviour (see FPC Heap
  unit tests). Build: fpc test_mac_heap.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_heap;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: mac_Buffer;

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

  mac_ClearBuffer(B);
  Check(mac_Heappush(B, 5.0), 'push 5');
  Check(mac_Heappush(B, 3.0), 'push 3');
  Check(mac_Heappush(B, 8.0), 'push 8');
  Check(mac_Heappush(B, 1.0), 'push 1');
  Check(B.Count = 4, 'count after pushes');
  Check(B.Data[0] = 1.0, 'heap root is minimum golden');
  Check(mac_Heappop(B) = 1.0, 'pop 1 golden');
  Check(mac_Heappop(B) = 3.0, 'pop 3 golden');
  Check(mac_Heappop(B) = 5.0, 'pop 5 golden');
  Check(mac_Heappop(B) = 8.0, 'pop 8 golden');
  Check(mac_Heappop(B) = 0.0, 'pop empty returns 0');
  Check(mac_LastError = mac_ErrEmpty, 'pop empty error code');

  Check(mac_Heappushpop(B, 7.0) = 7.0, 'pushpop empty returns item');
  Check(B.Count = 0, 'pushpop empty leaves heap empty');
  mac_Heappush(B, 4.0);
  Check(mac_Heappushpop(B, 9.0) = 4.0, 'pushpop replaces larger root');
  Check(B.Data[0] = 9.0, 'pushpop root updated');

  Check(mac_Heapreplace(B, 2.0) = 9.0, 'heapreplace returns old root');
  Check(B.Data[0] = 2.0, 'heapreplace new root');
  mac_ClearBuffer(B);
  Check(mac_Heapreplace(B, 1.0) = 0.0, 'heapreplace empty returns 0');
  Check(mac_LastError = mac_ErrEmpty, 'heapreplace empty error code');

  { Heapify then drain in sorted order }
  mac_ClearBuffer(B);
  B.Data[0] := 5.0;
  B.Data[1] := 3.0;
  B.Data[2] := 8.0;
  B.Data[3] := 1.0;
  B.Data[4] := 3.0;
  B.Count := 5;
  mac_Heapify(B);
  Check(mac_Heappop(B) = 1.0, 'heapify pop 1 golden');
  Check(mac_Heappop(B) = 3.0, 'heapify pop 3 golden');
  Check(mac_Heappop(B) = 3.0, 'heapify pop 3 dup golden');
  Check(mac_Heappop(B) = 5.0, 'heapify pop 5 golden');
  Check(mac_Heappop(B) = 8.0, 'heapify pop 8 golden');

  { Max-heap variants drain in descending order }
  mac_ClearBuffer(B);
  B.Data[0] := 5.0;
  B.Data[1] := 3.0;
  B.Data[2] := 8.0;
  B.Data[3] := 1.0;
  B.Count := 4;
  mac_HeapifyMax(B);
  Check(mac_HeappopMax(B) = 8.0, 'max pop 8 golden');
  Check(mac_HeapreplaceMax(B, 10.0) = 5.0,
    'max replace returns old root golden');
  Check(mac_HeappopMax(B) = 10.0, 'max pop 10 golden');
  Check(mac_HeappopMax(B) = 3.0, 'max pop 3 golden');
  Check(mac_HeappopMax(B) = 1.0, 'max pop 1 golden');
  Check(mac_HeappopMax(B) = 0.0, 'max pop empty returns 0');
  Check(mac_LastError = mac_ErrEmpty, 'max pop empty error code');

  { Buffer full }
  mac_ClearBuffer(B);
  B.Count := mac_MaxElements;
  Check(not mac_Heappush(B, 1.0), 'push into full buffer fails');
  Check(mac_LastError = mac_ErrBufferFull, 'buffer full error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
