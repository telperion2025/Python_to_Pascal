{ heap.py, sharedctypes.py, shared_memory.py and the barrier }

type
  { memory that is mapped from a file or, on Windows, a named mapping }
  TArena = class(TMpObject)
  private
    FSize: Int64;
    FMemory: PByte;
    FHandle: TMpHandle;
    FName: string;
    procedure Map;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
  public
    constructor Create(ASize: Int64);
    destructor Destroy; override;
  end;

  TBlock = record
    Arena: TArena;
    Start, Stop: Int64;
  end;

  TSharedHeap = class
  private
    { the process that the arenas belong to }
    FPid: Integer;
    FSize: Int64;
    FFree: array of TBlock;      { in the order in which they came }
    FArenas: array of TArena;
    function NewArena(Size: Int64): TBlock;
    function Take(Size: Int64): TBlock;
    procedure AddFree(B: TBlock);
    procedure Reset;
  public
    constructor Create;
    function GetBlock(Size: Int64): TBlock;
    procedure FreeBlock(const B: TBlock);
  end;

const
  ARENA_PAGE = 4096;
  { an arena of this size is given back when it is empty; smaller ones are
    kept, and double in size up to it }
  BIG_ARENA = 4 * 1024 * 1024;

var
  SharedHeap: TSharedHeap = nil;

{$IFDEF UNIX}
function MapShared(Fd: LongInt; Size: Int64): PByte;
var
  P: Pointer;
begin
  P := fpMMap(nil, Size, PROT_READ or PROT_WRITE, MAP_SHARED, Fd, 0);
  { the call gives -1 for an error, not nil }
  if P = Pointer(-1) then
    raise PyOSError(fpGetErrno);
  Result := P;
end;

function ArenaDirectory(Size: Int64): string;
{$IFDEF LINUX}
var
  Info_: TStatFs;
begin
  Info_ := Default(TStatFs);
  { in memory, if there is room }
  if (fpStatFs('/dev/shm', @Info_) = 0) and
    (Int64(Info_.bavail) * Info_.bsize >= Size) then
    Exit('/dev/shm');
{$ELSE}
begin
{$ENDIF}
  { else a file in our own folder }
  Result := TempDir;
end;

constructor TArena.Create(ASize: Int64);
var
  Path: string;
  I: Integer;
  Fd: LongInt;
begin
  inherited Create;
  FHandle := -1;
  FSize := ASize;
  Path := ArenaDirectory(ASize) + '/pym-' + IntToStr(CurrentPid) + '-';
  Fd := -1;
  { try new names until one is free }
  for I := 1 to 100 do
  begin
    FName := Path + RandomName;
    { only this user can open it, and it must not exist yet }
    Fd := fpOpen(FName, O_RDWR or O_CREAT or O_EXCL, &600);
    if (Fd >= 0) or (fpGetErrno <> ESysEEXIST) then
      Break;
  end;
  if Fd < 0 then
    raise PyOSError(fpGetErrno, PythonReprStr(FName));
  FHandle := Fd;
  SetCloseOnExec(Fd);
  { the name is not needed any more, the handle keeps the file }
  fpUnlink(FName);
  { a new file is empty, so give it its size }
  if fpFTruncate(Fd, ASize) < 0 then
    raise PyOSError(fpGetErrno);
  Map;
end;

procedure TArena.Map;
begin
  FMemory := MapShared(FHandle, FSize);
end;

destructor TArena.Destroy;
begin
  if FMemory <> nil then
    fpMUnmap(FMemory, FSize);
  if FHandle >= 0 then
    fpClose(FHandle);
  inherited Destroy;
end;

function TArena.GetState: TPickleValue;
begin
  AssertSpawning;
  { the child gets the handle, as there is no name }
  Result := MpArgs([FSize, Int64(SpawningPopen.DuplicateForChild(
    FHandle))]);
end;

procedure TArena.SetState(const State: TPickleValue);
begin
  FSize := MpInt(State.Items[0]);
  FHandle := InheritedHandle(MpInt(State.Items[1]));
  Map;
end;
{$ELSE}
function win_CreateFileMapping(F: THandle; Security: Pointer; Protect, Hi,
  Lo: DWORD; Name: PChar): THandle; stdcall;
  external 'kernel32' name 'CreateFileMappingA';
function win_OpenFileMapping(Access: DWORD; Inherit: LongBool; Name: PChar):
  THandle; stdcall; external 'kernel32' name 'OpenFileMappingA';

{ a new mapping; False if the name is taken }
function NewMapping(const Name: string; Size: Int64; out H: THandle):
  Boolean;
begin
  { not a file, but memory of the system }
  H := win_CreateFileMapping(INVALID_HANDLE_VALUE, nil, PAGE_READWRITE,
    DWORD(Size shr 32), DWORD(Size), PChar(Name));
  if H = 0 then
    RaiseLastError;
  { the call also works for a name that is taken }
  Result := GetLastError <> ERROR_ALREADY_EXISTS;
  if not Result then
    CloseHandle(H);
end;

function MapHandle(H: THandle): PByte;
begin
  { 0 as the size means all of it }
  Result := MapViewOfFile(H, FILE_MAP_WRITE, 0, 0, 0);
  if Result = nil then
    RaiseLastError;
end;

constructor TArena.Create(ASize: Int64);
var
  I: Integer;
  H: THandle;
begin
  inherited Create;
  FSize := ASize;
  { try new names until one is free }
  for I := 1 to 100 do
  begin
    FName := 'pym-' + IntToStr(CurrentPid) + '-' + RandomName;
    if NewMapping(FName, ASize, H) then
    begin
      FHandle := TMpHandle(H);
      Map;
      Exit;
    end;
  end;
  raise EPyFileExistsError.Create('Cannot find name for new mmap');
end;

procedure TArena.Map;
begin
  FMemory := MapHandle(THandle(FHandle));
end;

destructor TArena.Destroy;
begin
  if FMemory <> nil then
    UnmapViewOfFile(FMemory);
  if FHandle <> 0 then
    CloseHandle(THandle(FHandle));
  inherited Destroy;
end;

function TArena.GetState: TPickleValue;
begin
  AssertSpawning;
  { on Windows the name is enough }
  Result := MpArgs([FSize, FName]);
end;

procedure TArena.SetState(const State: TPickleValue);
var
  H: THandle;
begin
  FSize := MpInt(State.Items[0]);
  FName := State.Items[1].StringValue;
  { the parent still has it open, so it is there }
  H := win_OpenFileMapping(FILE_MAP_WRITE, False, PChar(FName));
  if H = 0 then
    RaiseLastError;
  FHandle := TMpHandle(H);
  Map;
end;
{$ENDIF}

{ ---- the heap ---- }

function RoundUp(N, Alignment: Int64): Int64;
begin
  { only works for powers of 2 }
  Result := (N + Alignment - 1) and not (Alignment - 1);
end;

constructor TSharedHeap.Create;
begin
  inherited Create;
  Reset;
end;

procedure TSharedHeap.Reset;
begin
  FPid := CurrentPid;
  FSize := ARENA_PAGE;
  FFree := nil;
  { the arenas of a parent are just forgotten }
  FArenas := nil;
end;

function TSharedHeap.NewArena(Size: Int64): TBlock;
var
  Len: Int64;
begin
  { whole pages, and larger from time to time }
  Len := RoundUp(Max(FSize, Size), ARENA_PAGE);
  if FSize < BIG_ARENA then
    FSize := FSize * 2;
  Info('allocating a new mmap of length ' + IntToStr(Len));
  Result.Arena := TArena.Create(Len);
  Result.Start := 0;
  Result.Stop := Len;
  SetLength(FArenas, Length(FArenas) + 1);
  FArenas[High(FArenas)] := Result.Arena;
end;

{ the smallest that is large enough, and of these the last one freed }
function TSharedHeap.Take(Size: Int64): TBlock;
var
  I, Best: Integer;
  Len, BestLen: Int64;
begin
  Best := -1;
  BestLen := 0;
  for I := 0 to High(FFree) do
  begin
    Len := FFree[I].Stop - FFree[I].Start;
    { with the same size the later one wins }
    if (Len >= Size) and ((Best < 0) or (Len <= BestLen)) then
    begin
      Best := I;
      BestLen := Len;
    end;
  end;
  { no free block is large enough }
  if Best < 0 then
    Exit(NewArena(Size));
  Result := FFree[Best];
  Delete(FFree, Best, 1);
end;

{ joins B with its free neighbours }
procedure TSharedHeap.AddFree(B: TBlock);
var
  I: Integer;
begin
  { there can be one on each side }
  for I := High(FFree) downto 0 do
    if (FFree[I].Arena = B.Arena) and ((FFree[I].Stop = B.Start) or
      (FFree[I].Start = B.Stop)) then
    begin
      B.Start := Min(B.Start, FFree[I].Start);
      B.Stop := Max(B.Stop, FFree[I].Stop);
      Delete(FFree, I, 1);
    end;
  { the whole arena is free }
  if (B.Start = 0) and (B.Stop = B.Arena.FSize) and
    (B.Arena.FSize >= BIG_ARENA) then
  begin
    for I := High(FArenas) downto 0 do
      if FArenas[I] = B.Arena then
        Delete(FArenas, I, 1);
    B.Arena.Free;
    Exit;
  end;
  { at the end, so it counts as the last one freed }
  SetLength(FFree, Length(FFree) + 1);
  FFree[High(FFree)] := B;
end;

function TSharedHeap.GetBlock(Size: Int64): TBlock;
var
  Rest: TBlock;
begin
  EnterCriticalSection(BaseLock);
  try
    { what the parent has must not be given away in a forked child }
    if FPid <> CurrentPid then
      Reset;
    { all blocks start at a multiple of 8 }
    Size := RoundUp(Max(Size, Int64(1)), 8);
    Result := Take(Size);
    { give back what is too much }
    if Result.Start + Size < Result.Stop then
    begin
      Rest := Result;
      Rest.Start := Result.Start + Size;
      Result.Stop := Rest.Start;
      AddFree(Rest);
    end;
  finally
    LeaveCriticalSection(BaseLock);
  end;
end;

procedure TSharedHeap.FreeBlock(const B: TBlock);
begin
  EnterCriticalSection(BaseLock);
  try
    { a child has no right to free what the parent has }
    if FPid = CurrentPid then
      AddFree(B);
  finally
    LeaveCriticalSection(BaseLock);
  end;
end;

constructor TMpBuffer.Create(ASize: Int64);
var
  B: TBlock;
begin
  inherited Create;
  if ASize < 0 then
    raise EPyValueError.Create('Size ' + IntToStr(ASize) +
      ' out of range');
  FSize := ASize;
  B := SharedHeap.GetBlock(ASize);
  { the arena can hold many blocks }
  FArena := B.Arena;
  FStart := B.Start;
  FStop := B.Stop;
  FPid := CurrentPid;
end;

destructor TMpBuffer.Destroy;
var
  B: TBlock;
begin
  { one that came from another process does not free it }
  if (FArena <> nil) and (FPid = CurrentPid) then
  begin
    B.Arena := TArena(FArena);
    B.Start := FStart;
    B.Stop := FStop;
    SharedHeap.FreeBlock(B);
  end;
  inherited Destroy;
end;

function TMpBuffer.GetMemory: Pointer;
begin
  Result := TArena(FArena).FMemory + FStart;
end;

function TMpBuffer.GetState: TPickleValue;
begin
  AssertSpawning;
  Result := MpArgs([FArena, FStart, FStop, FSize]);
end;

procedure TMpBuffer.SetState(const State: TPickleValue);
begin
  FArena := MpObj(State.Items[0]);
  FStart := MpInt(State.Items[1]);
  FStop := MpInt(State.Items[2]);
  FSize := MpInt(State.Items[3]);
  { no process has this number, so it is never freed here }
  FPid := -1;
end;

{ ---- barrier ---- }

const
  { its states }
  BAR_FILLING = 0;
  BAR_DRAINING = 1;
  BAR_RESETTING = -1;
  BAR_BROKEN = -2;

constructor TMpBarrier.Create(AParties: Integer; AAction: TMpProc;
  ATimeout: Double; ACtx: TMpContext);
begin
  inherited Create;
  FParties := AParties;
  FAction := AAction;
  FTimeout := ATimeout;
  FCond := TMpCondition.Create(nil, ACtx);
  FBuffer := TMpBuffer.Create(8);
  { state and count stand in shared memory, 4 bytes each }
  FState := FBuffer.Memory;
  FCount := FState + 1;
  FState^ := BAR_FILLING;
  FCount^ := 0;
end;

destructor TMpBarrier.Destroy;
begin
  FCond.Free;
  FBuffer.Free;
  inherited Destroy;
end;

function TMpBarrier.PyType: string;
begin
  Result := 'Barrier';
end;

function TMpBarrier.GetState: TPickleValue;
var
  Action: TPickleValue;
begin
  AssertSpawning;
  Action := FunctionName(ProcCallable(FAction));
  Result := MpArgs([FParties, @Action, FTimeout, FCond, FBuffer]);
end;

procedure TMpBarrier.SetState(const State: TPickleValue);
begin
  FParties := MpInt(State.Items[0]);
  { the function was sent as its name }
  FAction := FunctionOf(State.Items[1]).Proc;
  FTimeout := MpFloat(State.Items[2]);
  FCond := TMpCondition(MpObj(State.Items[3]));
  FBuffer := TMpBuffer(MpObj(State.Items[4]));
  { the address is different in each process }
  FState := FBuffer.Memory;
  FCount := FState + 1;
end;

function TMpBarrier.Wait(Timeout: Double): Integer;
begin
  { the time given in the constructor }
  if IsNone(Timeout) then
    Timeout := FTimeout;
  FCond.Acquire;
  try
    { the last round must be over first }
    Enter;
    Result := FCount^;
    Inc(FCount^);
    try
      { the last one opens the barrier }
      if Result + 1 = FParties then
        DoRelease
      else
        DoWait(Timeout);
    finally
      { also after an error }
      Dec(FCount^);
      if (FCount^ = 0) and ((FState^ = BAR_RESETTING) or
        (FState^ = BAR_DRAINING)) then
      { the last one that leaves gets it ready for the next round }
      begin
        FState^ := BAR_FILLING;
        FCond.NotifyAll;
      end;
    end;
  finally
    FCond.Release;
  end;
end;

procedure TMpBarrier.Enter;
begin
  { others are still leaving }
  while (FState^ = BAR_RESETTING) or (FState^ = BAR_DRAINING) do
    FCond.Wait;
  { the only state that is left here is broken }
  if FState^ < 0 then
    raise EMpBrokenBarrierError.Create('');
end;

procedure TMpBarrier.DoRelease;
begin
  try
    { the last one runs the action, while all others wait }
    if Assigned(FAction) then
      FAction(PickleTuple);
    FState^ := BAR_DRAINING;
    FCond.NotifyAll;
  except
    { an error there breaks the barrier for all }
    DoBreak;
    raise;
  end;
end;

procedure TMpBarrier.DoWait(Timeout: Double);

  function Changed: Boolean;
  begin
    Result := FState^ <> BAR_FILLING;
  end;

begin
  if not FCond.WaitFor(@Changed, Timeout) then
  begin
    { too late, so the others cannot go on either }
    DoBreak;
    raise EMpBrokenBarrierError.Create('');
  end;
  if FState^ < 0 then
    raise EMpBrokenBarrierError.Create('');
end;

procedure TMpBarrier.DoBreak;
begin
  FState^ := BAR_BROKEN;
  FCond.NotifyAll;
end;

procedure TMpBarrier.Reset;
begin
  FCond.Acquire;
  try
    { those that wait get an error first }
    if FCount^ > 0 then
    begin
      if (FState^ = BAR_FILLING) or (FState^ = BAR_BROKEN) then
        FState^ := BAR_RESETTING;
    end
    else
      FState^ := BAR_FILLING;
    FCond.NotifyAll;
  finally
    FCond.Release;
  end;
end;

procedure TMpBarrier.Abort;
begin
  FCond.Acquire;
  try
    DoBreak;
  finally
    FCond.Release;
  end;
end;

function TMpBarrier.GetWaiting: Integer;
begin
  Result := 0;
  { in all other states nobody counts as waiting }
  if FState^ = BAR_FILLING then
    Result := FCount^;
end;

function TMpBarrier.GetBroken: Boolean;
begin
  Result := FState^ = BAR_BROKEN;
end;

function TMpBarrier.Repr: string;
begin
  Result := '<multiprocessing.synchronize.Barrier at 0x' +
    LowerCase(HexStr(PtrUInt(Self), 12)) + ': ';
  if Broken then
    Result := Result + 'broken>'
  else
    Result := Result + SysUtils.Format('waiters=%d/%d>', [Waiting,
      Parties]);
end;

{ ---- ctypes ---- }

const
  { the codes of ctypes, and c for a single byte }
  TYPE_CODES = 'cubBhHiIlLqQfd';

{ ctypes has one class for types of the same size }
function CTypeName(Code: Char): string;
begin
  case Code of
    'c': Result := 'c_char';
    'u': Result := 'c_wchar';
    'b': Result := 'c_byte';
    'B': Result := 'c_ubyte';
    'h': Result := 'c_short';
    'H': Result := 'c_ushort';
    { a long has 4 bytes on Windows }
    {$IFDEF WINDOWS}
    'i', 'l': Result := 'c_long';
    'I', 'L': Result := 'c_ulong';
    'q': Result := 'c_longlong';
    'Q': Result := 'c_ulonglong';
    {$ELSE}
    'i': Result := 'c_int';
    'I': Result := 'c_uint';
    'l', 'q': Result := 'c_long';
    'L', 'Q': Result := 'c_ulong';
    {$ENDIF}
    'f': Result := 'c_float';
  else
    Result := 'c_double';
  end;
end;

function CTypeSize(Code: Char): Integer;
begin
  case Code of
    'c', 'b', 'B': Result := 1;
    'h', 'H': Result := 2;
    'i', 'I', 'f': Result := 4;
    { wchar_t is different too }
    'u': Result := {$IFDEF WINDOWS}2{$ELSE}4{$ENDIF};
    'l', 'L': Result := {$IFDEF WINDOWS}4{$ELSE}SizeOf(PtrInt){$ENDIF};
  else
    Result := 8;
  end;
end;

{ the low 64 bits, as ctypes takes them }
function LowBits(const V: TPickleValue): Int64;
var
  A: TBigNum;
begin
  { it fits, so nothing has to be cut }
  if (V.Kind <> pkInt) or BigTryToInt64(V.IntValue, Result) then
    Exit(MpInt(V));
  A := BigAbs(V.IntValue);
  { the lower half }
  Result := BigToInt64(BigSub(A, BigShl(BigShr(A, 32), 32)));
  A := BigShr(A, 32);
  {$PUSH}{$Q-}{$R-}
  { the upper half, in its place }
  Result := Result or (BigToInt64(BigSub(A, BigShl(BigShr(A, 32), 32)))
    shl 32);
  { as with numbers in two's complement }
  if BigSign(V.IntValue) < 0 then
    Result := -Result;
  {$POP}
end;

{ the characters of a UTF-8 string }
function SplitChars(const S: string): TStringArray;
var
  I, J: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  begin
    J := I + 1;
    { the following bytes of a character }
    while (J <= Length(S)) and (Ord(S[J]) and $C0 = $80) do
      Inc(J);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, I, J - I);
    I := J;
  end;
end;

function CodePoint(const C: string): LongWord;
var
  I: Integer;
begin
  { the first byte tells how many follow }
  Result := Ord(C[1]);
  if Result < $80 then
    Exit;
  { without the bits that give the length }
  Result := Result and ($7F shr Length(C));
  for I := 2 to Length(C) do
    Result := (Result shl 6) or (Ord(C[I]) and $3F);
end;

function CharOf(C: LongWord): string;
begin
  { one to four bytes, by the size of the code }
  if C < $80 then
    Result := Chr(C)
  else if C < $800 then
    Result := Chr($C0 or (C shr 6)) + Chr($80 or (C and $3F))
  else if C < $10000 then
    Result := Chr($E0 or (C shr 12)) + Chr($80 or ((C shr 6) and $3F)) +
      Chr($80 or (C and $3F))
  else
    Result := Chr($F0 or ((C shr 18) and 7)) +
      Chr($80 or ((C shr 12) and $3F)) + Chr($80 or ((C shr 6) and $3F)) +
      Chr($80 or (C and $3F));
end;

function LoadItem(Code: Char; P: Pointer): TPickleValue;
var
  C: LongWord;
begin
  case Code of
    'c': Result := MpBytes(PChar(P)^);
    'u':
      begin
        {$IFDEF WINDOWS}
        C := PWord(P)^;
        {$ELSE}
        C := PLongWord(P)^;
        {$ENDIF}
        Result := PickleStr(CharOf(C));
      end;
    'b': Result := PickleInt(PShortInt(P)^);
    'B': Result := PickleInt(PByte(P)^);
    'h': Result := PickleInt(PSmallInt(P)^);
    'H': Result := PickleInt(PWord(P)^);
    'i': Result := PickleInt(PLongInt(P)^);
    'I': Result := PickleInt(PLongWord(P)^);
    {$IFDEF WINDOWS}
    'l': Result := PickleInt(PLongInt(P)^);
    'L': Result := PickleInt(PLongWord(P)^);
    {$ELSE}
    'l': Result := PickleInt(PPtrInt(P)^);
    'L': Result := PickleBigInt(BigFromUInt64(PPtrUInt(P)^));
    {$ENDIF}
    'q': Result := PickleInt(PInt64(P)^);
    'Q': Result := PickleBigInt(BigFromUInt64(PQWord(P)^));
    'f': Result := PickleFloat(PSingle(P)^);
  else
    Result := PickleFloat(PDouble(P)^);
  end;
end;

function ToSingle(F: Double): Single;
begin
  { above this limit it is rounded to infinity }
  if IsNan(F) or IsInfinite(F) or (Abs(F) < 3.4028235677973366e38) then
    Result := F
  else if F > 0 then
    Result := Infinity
  else
    Result := NegInfinity;
end;

{ what V is in C, in 8 bytes }
function ItemBits(Code: Char; const V: TPickleValue): QWord;
var
  Chars: TStringArray;
  F: Double;
  N: Int64;
begin
  Result := 0;
  case Code of
    'c':
      begin
        if (V.Kind in [pkBytes, pkByteArray]) and (Length(V.DataValue) = 1)
          then
          { bytes with one element }
          Exit(V.DataValue[0]);
        { or its number }
        if (V.Kind in [pkInt, pkBool]) then
        begin
          N := LowBits(V);
          if (N >= 0) and (N < 256) then
            Exit(N);
        end;
        raise EPyTypeError.Create('one character bytes, bytearray or ' +
          'integer expected');
      end;
    'u':
      begin
        if V.Kind <> pkStr then
          raise EPyTypeError.Create('unicode string expected instead of ' +
            MpTypeName(V) + ' instance');
        Chars := SplitChars(V.StringValue);
        { on Windows only what fits into 16 bits }
        if (Length(Chars) = 1) and ((CTypeSize('u') = 4) or
          (CodePoint(Chars[0]) < $10000)) then
          Exit(CodePoint(Chars[0]));
        raise EPyTypeError.Create('one character unicode string expected');
      end;
    'f', 'd':
      begin
        F := MpFloat(V);
        if (V.Kind = pkInt) and IsInfinite(F) then
          raise EPyOverflowError.Create('int too large to convert to ' +
            'float');
        if Code = 'd' then
          { the bits of the number, unchanged }
          Move(F, Result, 8)
        else
          PSingle(@Result)^ := ToSingle(F);
      end;
  else
    { numbers that are too large are cut, as ctypes does }
    Result := QWord(LowBits(V));
  end;
end;

procedure StoreBits(Code: Char; P: Pointer; Bits: QWord);
begin
  case CTypeSize(Code) of
    1: PByte(P)^ := Byte(Bits);
    2: PWord(P)^ := Word(Bits);
    { a Single has its bits at the start }
    4: if Code = 'f' then
        PSingle(P)^ := PSingle(@Bits)^
      else
        PLongWord(P)^ := LongWord(Bits);
  else
    PQWord(P)^ := Bits;
  end;
end;

procedure TMpRaw.Allocate(ATypeCode: Char; ALength: Int64);
var
  N: Int64;
begin
  if Pos(ATypeCode, TYPE_CODES) = 0 then
    { what ctypes says for an unknown code }
    raise EPyTypeError.Create('this type has no size');
  FTypeCode := ATypeCode;
  FItemSize := CTypeSize(ATypeCode);
  FLength := ALength;
  N := FItemSize;
  { a single value has the length -1 }
  if ALength >= 0 then
    N := N * ALength;
  AllocateBytes(N);
end;

procedure TMpRaw.AllocateBytes(N: Int64);
begin
  FBuffer := TMpBuffer.Create(N);
  { the block can have old data in it }
  FillChar(FBuffer.Memory^, N, 0);
end;

function TMpRaw.ByteSize: Int64;
begin
  Result := FBuffer.Size;
end;

destructor TMpRaw.Destroy;
begin
  { the buffer belongs to it also in a new process, but there it does not
    free the memory }
  FBuffer.Free;
  inherited Destroy;
end;

function TMpRaw.GetData: Pointer;
begin
  Result := FBuffer.Memory;
end;

function TMpRaw.CName: string;
begin
  Result := CTypeName(FTypeCode);
end;

function TMpRaw.GetState: TPickleValue;
begin
  AssertSpawning;
  Result := MpArgs([FTypeCode, FLength, FBuffer]);
end;

procedure TMpRaw.SetState(const State: TPickleValue);
begin
  FTypeCode := State.Items[0].StringValue[1];
  FItemSize := CTypeSize(FTypeCode);
  FLength := MpInt(State.Items[1]);
  FBuffer := TMpBuffer(MpObj(State.Items[2]));
end;

constructor TMpRawValue.Create(ATypeCode: Char;
  const Initial: TPickleValue);
begin
  inherited Create;
  Allocate(ATypeCode, -1);
  if Initial.Kind <> pkNone then
    SetValue(Initial);
end;

{ zero to start with }
constructor TMpRawValue.Create(ATypeCode: Char);
begin
  Create(ATypeCode, PickleNone);
end;

function TMpRawValue.GetValue: TPickleValue;
begin
  Result := LoadItem(FTypeCode, Data);
end;

procedure TMpRawValue.SetValue(const V: TPickleValue);
begin
  StoreBits(FTypeCode, Data, ItemBits(FTypeCode, V));
end;

function TMpRawValue.Repr: string;
begin
  Result := CName + '(' + MpRepr(GetValue) + ')';
end;

{ the elements of a value that Python can iterate over }
function ItemsOf(const V: TPickleValue): TPickleValue;
var
  I: Integer;
  Chars: TStringArray;
begin
  Result := PickleList;
  case V.Kind of
    { shared until somebody changes them }
    pkList, pkTuple, pkSet, pkFrozenSet: Result.Items := V.Items;
    pkDict: Result.Items := V.Keys;
    pkBytes, pkByteArray:
      begin
        SetLength(Result.Items, Length(V.DataValue));
        for I := 0 to High(V.DataValue) do
          Result.Items[I] := PickleInt(V.DataValue[I]);
      end;
    pkStr:
      begin
        Chars := SplitChars(V.StringValue);
        SetLength(Result.Items, Length(Chars));
        for I := 0 to High(Chars) do
          Result.Items[I] := PickleStr(Chars[I]);
      end;
  else
    raise EPyTypeError.Create('object of type ''' + MpTypeName(V) +
      ''' has no len()');
  end;
end;

constructor TMpRawArray.Create(ATypeCode: Char;
  const Initial: TPickleValue);
var
  L: TPickleValue;
  I: Integer;
begin
  inherited Create;
  FLength := -1;
  if Initial.Kind in [pkInt, pkBool] then
  begin
    { a number is a length, not a value }
    if MpInt(Initial) < 0 then
      raise EPyValueError.Create('Array length must be >= 0, not ' +
        MpRepr(Initial));
    Allocate(ATypeCode, MpInt(Initial));
    Exit;
  end;
  L := ItemsOf(Initial);
  { as many as there are values }
  Allocate(ATypeCode, Length(L.Items));
  for I := 0 to High(L.Items) do
    SetItem(I, L.Items[I]);
end;

constructor TMpRawArray.Create(ATypeCode: Char; ALength: Int64);
begin
  Create(ATypeCode, PickleInt(ALength));
end;

function TMpRawArray.Repr: string;
begin
  Result := SysUtils.Format('<multiprocessing.sharedctypes.%s_Array_%d ' +
    'object at 0x%s>', [CName, FLength,
    LowerCase(HexStr(PtrUInt(Self), 12))]);
end;

function TMpRawArray.Locate(I: Int64): Pointer;
begin
  { from the end }
  if I < 0 then
    I := I + FLength;
  if (I < 0) or (I >= FLength) then
    raise EPyIndexError.Create('invalid index');
  Result := Data + I * FItemSize;
end;

function TMpRawArray.GetItem(I: Int64): TPickleValue;
begin
  Result := LoadItem(FTypeCode, Locate(I));
end;

procedure TMpRawArray.SetItem(I: Int64; const V: TPickleValue);
var
  P: Pointer;
begin
  P := Locate(I);
  StoreBits(FTypeCode, P, ItemBits(FTypeCode, V));
end;

{ slice.indices(Len); returns the number of elements }
function SliceIndices(Len: Int64; var Start, Stop: Int64; Step: Int64):
  Int64;

  procedure Fix(var X: Int64; Default_: Int64);
  begin
    { not given }
    if X = MP_DEFAULT then
      X := Default_
    else
    begin
      { from the end }
      if X < 0 then
        X := X + Len;
      { still before the start or behind the end, so cut it }
      if X < 0 then
        X := -Ord(Step < 0)
      else if X >= Len then
        X := Len - Ord(Step < 0);
    end;
  end;

begin
  if Step = 0 then
    raise EPyValueError.Create('slice step cannot be zero');
  if Step > 0 then
  begin
    Fix(Start, 0);
    Fix(Stop, Len);
    Result := 0;
    { rounded up }
    if Start < Stop then
      Result := (Stop - Start - 1) div Step + 1;
  end
  else
  begin
    { backwards from the last one }
    Fix(Start, Len - 1);
    Fix(Stop, -1);
    Result := 0;
    if Stop < Start then
      Result := (Start - Stop - 1) div (-Step) + 1;
  end;
end;

function TMpRawArray.Slice(Start, Stop, Step: Int64): TPickleValue;
var
  I, N: Int64;
  S: string;
  B: TByteArray;
begin
  N := SliceIndices(FLength, Start, Stop, Step);
  case FTypeCode of
    'c':
      begin
        B := nil;
        { bytes for c }
        SetLength(B, N);
        for I := 0 to N - 1 do
          B[I] := PByte(Data)[Start + I * Step];
        Result := PickleBytes(B);
      end;
    'u':
      begin
        { one text for u }
        S := '';
        for I := 0 to N - 1 do
          S := S + GetItem(Start + I * Step).StringValue;
        Result := PickleStr(S);
      end;
  else
    Result := PickleList;
    SetLength(Result.Items, N);
    for I := 0 to N - 1 do
      Result.Items[I] := GetItem(Start + I * Step);
  end;
end;

procedure TMpRawArray.SetSlice(Start, Stop, Step: Int64;
  const V: TPickleValue);
var
  I, N: Int64;
  L: TPickleValue;
begin
  N := SliceIndices(FLength, Start, Stop, Step);
  L := PickleList;
  { any sequence will do }
  if V.Kind in [pkList, pkTuple, pkStr, pkBytes, pkByteArray] then
    L := ItemsOf(V)
  else if N = 0 then
    { not even an empty slice takes this }
    N := -1;
  if Length(L.Items) <> N then
    raise EPyValueError.Create('Can only assign sequence of same size');
  for I := 0 to N - 1 do
    SetItem(Start + I * Step, L.Items[I]);
end;

procedure NeedChars(A: TMpRawArray; const Name: string);
begin
  { the names of these attributes only exist for c }
  if A.TypeCode <> 'c' then
    raise EPyAttributeError.Create('''' + A.CName + '_Array_' +
      IntToStr(A.Len) + ''' object has no attribute ''' + Name + '''');
end;

function TMpRawArray.GetRaw: TPickleValue;
begin
  NeedChars(Self, 'raw');
  Result := Slice;
end;

function TMpRawArray.GetValue: TPickleValue;
var
  N: Int64;
begin
  NeedChars(Self, 'value');
  N := 0;
  { up to the first zero, as in C }
  while (N < FLength) and (PByte(Data)[N] <> 0) do
    Inc(N);
  Result := Slice(0, N);
end;

procedure TMpRawArray.SetRaw(const V: TPickleValue);
begin
  NeedChars(Self, 'raw');
  { the whole memory, so zeros count too }
  if not (V.Kind in [pkBytes, pkByteArray]) then
    raise EPyTypeError.Create('a bytes-like object is required, not ''' +
      MpTypeName(V) + '''');
  if Length(V.DataValue) > FLength then
    raise EPyValueError.Create('byte string too long');
  if V.DataValue <> nil then
    Move(V.DataValue[0], Data^, Length(V.DataValue));
end;

procedure TMpRawArray.SetValue(const V: TPickleValue);
var
  N: Int64;
begin
  NeedChars(Self, 'value');
  if V.Kind <> pkBytes then
    raise EPyTypeError.Create('bytes expected instead of ' +
      MpTypeName(V) + ' instance');
  N := Length(V.DataValue);
  if N > FLength then
    raise EPyValueError.Create('byte string too long');
  if N > 0 then
    Move(V.DataValue[0], Data^, N);
  { a zero ends it, if there is room for one }
  if N < FLength then
    PByte(Data)[N] := 0;
end;

{ ---- with a lock ---- }

procedure TMpSynchronized.Init(ALock: TMpSemLock; ACtx: TMpContext);
begin
  FLock := ALock;
  if FLock = nil then
  begin
    { the same process may take it twice }
    FLock := TMpRLock.Create(ACtx);
    FOwnsLock := True;
  end;
end;

destructor TMpSynchronized.Destroy;
begin
  FObj.Free;
  if FOwnsLock then
    FLock.Free;
  inherited Destroy;
end;

function TMpSynchronized.GetState: TPickleValue;
begin
  AssertSpawning;
  Result := MpArgs([FObj, FLock]);
end;

procedure TMpSynchronized.SetState(const State: TPickleValue);
begin
  FObj := TMpRaw(MpObj(State.Items[0]));
  FLock := TMpSemLock(MpObj(State.Items[1]));
end;

procedure TMpSynchronized.Acquire;
begin
  FLock.Acquire;
end;

procedure TMpSynchronized.Release;
begin
  FLock.Release;
end;

function TMpSynchronized.Repr: string;
begin
  Result := '<' + PyType + ' wrapper for ' + FObj.Repr + '>';
end;

constructor TMpValue.Create(ATypeCode: Char; const Initial: TPickleValue;
  ALock: TMpSemLock; ACtx: TMpContext);
begin
  inherited Create;
  FObj := TMpRawValue.Create(ATypeCode, Initial);
  Init(ALock, ACtx);
end;

constructor TMpValue.Create(ATypeCode: Char);
begin
  Create(ATypeCode, PickleNone);
end;

function TMpValue.PyType: string;
begin
  Result := 'Synchronized';
end;

function TMpValue.GetObj: TMpRawValue;
begin
  Result := TMpRawValue(FObj);
end;

function TMpValue.GetValue: TPickleValue;
begin
  FLock.Acquire;
  try
    Result := Obj.Value;
  finally
    FLock.Release;
  end;
end;

procedure TMpValue.SetValue(const V: TPickleValue);
begin
  FLock.Acquire;
  try
    Obj.Value := V;
  finally
    FLock.Release;
  end;
end;

function TMpValue.GetInt: Int64;
begin
  Result := MpInt(GetValue);
end;

procedure TMpValue.SetInt(V: Int64);
begin
  SetValue(PickleInt(V));
end;

function TMpValue.GetFloat: Double;
begin
  Result := MpFloat(GetValue);
end;

procedure TMpValue.SetFloat(V: Double);
begin
  SetValue(PickleFloat(V));
end;

constructor TMpArray.Create(ATypeCode: Char; const Initial: TPickleValue;
  ALock: TMpSemLock; ACtx: TMpContext);
begin
  inherited Create;
  FObj := TMpRawArray.Create(ATypeCode, Initial);
  Init(ALock, ACtx);
end;

constructor TMpArray.Create(ATypeCode: Char; ALength: Int64);
begin
  Create(ATypeCode, PickleInt(ALength));
end;

function TMpArray.PyType: string;
begin
  Result := 'SynchronizedArray';
  if FObj.TypeCode = 'c' then
    Result := 'SynchronizedString';
end;

function TMpArray.GetObj: TMpRawArray;
begin
  Result := TMpRawArray(FObj);
end;

function TMpArray.GetLen: Int64;
begin
  Result := Obj.Len;
end;

function TMpArray.GetItem(I: Int64): TPickleValue;
begin
  FLock.Acquire;
  try
    Result := Obj[I];
  finally
    FLock.Release;
  end;
end;

procedure TMpArray.SetItem(I: Int64; const V: TPickleValue);
begin
  FLock.Acquire;
  try
    Obj[I] := V;
  finally
    FLock.Release;
  end;
end;

function TMpArray.Slice(Start, Stop, Step: Int64): TPickleValue;
begin
  FLock.Acquire;
  try
    Result := Obj.Slice(Start, Stop, Step);
  finally
    FLock.Release;
  end;
end;

procedure TMpArray.SetSlice(Start, Stop, Step: Int64;
  const V: TPickleValue);
begin
  FLock.Acquire;
  try
    Obj.SetSlice(Start, Stop, Step, V);
  finally
    FLock.Release;
  end;
end;

procedure NeedString(A: TMpArray; const Name: string);
begin
  if A.Obj.TypeCode <> 'c' then
    { as in ctypes only char arrays have it }
    raise EPyAttributeError.Create('''SynchronizedArray'' object has no ' +
      'attribute ''' + Name + '''');
end;

function TMpArray.GetValue: TPickleValue;
begin
  NeedString(Self, 'value');
  FLock.Acquire;
  try
    Result := Obj.Value;
  finally
    FLock.Release;
  end;
end;

procedure TMpArray.SetValue(const V: TPickleValue);
begin
  NeedString(Self, 'value');
  FLock.Acquire;
  try
    Obj.Value := V;
  finally
    FLock.Release;
  end;
end;

function TMpArray.GetRaw: TPickleValue;
begin
  NeedString(Self, 'raw');
  FLock.Acquire;
  try
    Result := Obj.Raw;
  finally
    FLock.Release;
  end;
end;

procedure TMpArray.SetRaw(const V: TPickleValue);
begin
  NeedString(Self, 'raw');
  FLock.Acquire;
  try
    Obj.Raw := V;
  finally
    FLock.Release;
  end;
end;

{ ---- shared memory with a name ---- }

function ShmFilename: string;
var
  B: TByteArray;
  I: Integer;
begin
  Result := {$IFDEF WINDOWS}'wnsm_'{$ELSE}'/psm_'{$ENDIF};
  { random, as in Python }
  B := SysRand.RandBytes(4);
  for I := 0 to 3 do
    Result := Result + LowerCase(HexStr(B[I], 2));
end;

{$IFDEF UNIX}
const
  {$IFDEF LINUX}
  SHM_LIB = 'rt';
  {$ELSE}
  SHM_LIB = 'c';
  {$ENDIF}

function c_shm_open(Name: PChar; Flags: Integer; Mode: Cardinal): Integer;
  cdecl; external SHM_LIB name 'shm_open';
function c_shm_unlink(Name: PChar): Integer; cdecl;
  external SHM_LIB name 'shm_unlink';

{ what the resource tracker does with a name that is left }
procedure RemoveResource(Kind: Integer; const Name: string);
begin
  case RESOURCE_KINDS[Kind] of
    'semaphore':
      if c_sem_unlink(PChar(Name)) < 0 then
        raise PyOSError(fpGetCErrno);
    'shared_memory':
      if c_shm_unlink(PChar(Name)) < 0 then
        raise PyOSError(fpGetCErrno, PythonReprStr(Name));
  end;
end;

{ -1 with an errno }
function ShmOpen(const Name: string; Flags: Integer): LongInt;
begin
  repeat
    Result := c_shm_open(PChar(Name), Flags, &600);
  until (Result >= 0) or (fpGetCErrno <> ESysEINTR);
end;

procedure TMpSharedMemory.Open(const AName: string; ACreate: Boolean;
  ASize: Int64);
var
  Fd: LongInt;
  Flags, Err: Integer;
  Info_: Stat;
begin
  Flags := O_RDWR;
  { a new one must not exist yet }
  if ACreate then
    Flags := Flags or C_O_CREAT or C_O_EXCL;
  if AName = '' then
    { a name of our own: try until one is free }
    repeat
      FName := ShmFilename;
      Fd := ShmOpen(FName, Flags);
    until (Fd >= 0) or (fpGetCErrno <> ESysEEXIST)
  else
  begin
    { the system wants the slash }
    FName := '/' + AName;
    Fd := ShmOpen(FName, Flags);
  end;
  if Fd < 0 then
    raise PyOSError(fpGetCErrno, PythonReprStr(FName));
  FHandle := Fd;
  SetCloseOnExec(Fd);
  if ACreate and (fpFTruncate(Fd, ASize) < 0) then
  begin
    Err := fpGetErrno;
    { do not leave an empty one behind }
    Unlink;
    raise PyOSError(Err);
  end;
  Info_ := Default(Stat);
  { can be more than was asked for }
  if fpFStat(Fd, Info_) < 0 then
    raise PyOSError(fpGetErrno);
  FSize := Info_.st_size;
  FBuf := MapShared(Fd, FSize);
  { only by the one that has made it: Python also does it for the others,
    and so removes the memory of another program at the end of this one }
  FCreated := ACreate;
  if ACreate then
    MpTrackerRegister(FName, 'shared_memory');
end;

procedure TMpSharedMemory.Close;
var
  P: PByte;
  H: TMpHandle;
begin
  { so a second call does nothing }
  P := FBuf;
  FBuf := nil;
  if P <> nil then
    fpMUnmap(P, FSize);
  H := FHandle;
  FHandle := -1;
  if H >= 0 then
    fpClose(H);
end;

procedure TMpSharedMemory.Unlink;
begin
  if FName = '' then
    Exit;
  { the memory stays until all have closed it }
  if c_shm_unlink(PChar(FName)) < 0 then
    raise PyOSError(fpGetCErrno, PythonReprStr(FName));
  if not FCreated then
    { it may belong to a program with another tracker }
    MpTrackerRegister(FName, 'shared_memory');
  MpTrackerUnregister(FName, 'shared_memory');
end;

function TMpSharedMemory.GetName: string;
begin
  Result := FName;
  { the user does not see the slash }
  if Copy(Result, 1, 1) = '/' then
    Delete(Result, 1, 1);
end;
{$ELSE}
procedure TMpSharedMemory.Open(const AName: string; ACreate: Boolean;
  ASize: Int64);
var
  H: THandle;
  Info_: TMemoryBasicInformation;
begin
  FName := AName;
  if ACreate then
  begin
    if FName = '' then
      { a name of our own: try until one is free }
      repeat
        FName := ShmFilename;
      until NewMapping(FName, ASize, H)
    else if not NewMapping(FName, ASize, H) then
      raise EPyFileExistsError.CreateWin(ERROR_ALREADY_EXISTS, PY_EEXIST,
        PyStrError(PY_EEXIST), PythonReprStr(FName));
    FSize := ASize;
  end
  else
  begin
    H := win_OpenFileMapping(FILE_MAP_WRITE, False, PChar(FName));
    if H = 0 then
      raise PyWindowsError(GetLastError, PythonReprStr(FName));
  end;
  FHandle := TMpHandle(H);
  FBuf := MapHandle(H);
  if not ACreate then
  begin
    Info_ := Default(TMemoryBasicInformation);
    { Windows only tells whole pages }
    if VirtualQuery(FBuf, @Info_, SizeOf(Info_)) = 0 then
      RaiseLastError;
    FSize := Info_.RegionSize;
  end;
end;

procedure TMpSharedMemory.Close;
var
  P: PByte;
  H: TMpHandle;
begin
  P := FBuf;
  FBuf := nil;
  if P <> nil then
    UnmapViewOfFile(P);
  H := FHandle;
  FHandle := -1;
  if H <> -1 then
    CloseHandle(THandle(H));
end;

procedure TMpSharedMemory.Unlink;
{ Windows removes it with the last handle }
begin
end;

function TMpSharedMemory.GetName: string;
begin
  Result := FName;
end;
{$ENDIF}

constructor TMpSharedMemory.Create(const AName: string; ACreate: Boolean;
  ASize: Int64);
begin
  inherited Create;
  FHandle := -1;
  if ASize < 0 then
    raise EPyValueError.Create('''size'' must be a positive integer');
  if ACreate and (ASize = 0) then
    raise EPyValueError.Create('''size'' must be a positive number ' +
      'different from zero');
  if not ACreate and (AName = '') then
    raise EPyValueError.Create('''name'' can only be None if create=True');
  Open(AName, ACreate, ASize);
end;

destructor TMpSharedMemory.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TMpSharedMemory.PyType: string;
begin
  Result := 'SharedMemory';
end;

function TMpSharedMemory.GetState: TPickleValue;
begin
  Result := MpArgs([Name, FSize]);
end;

procedure TMpSharedMemory.SetState(const State: TPickleValue);
{ so Close is safe if Open fails }
begin
  FHandle := -1;
  Open(State.Items[0].StringValue, False, 0);
end;

procedure TMpSharedMemory.Check;
begin
  if FBuf = nil then
    { what Python says for buf after close }
    raise EPyTypeError.Create('''NoneType'' object is not subscriptable');
end;

function TMpSharedMemory.ReadBytes(Offset, Count: Int64): RawByteString;
var
  Stop: Int64;
begin
  Check;
  Stop := Offset + Count;
  { cuts at the end, as a slice does }
  Count := SliceIndices(FSize, Offset, Stop, 1);
  Result := '';
  SetLength(Result, Count);
  if Count > 0 then
    Move(FBuf[Offset], Result[1], Count);
end;

procedure TMpSharedMemory.WriteBytes(Offset: Int64;
  const S: RawByteString);
var
  Stop: Int64;
begin
  Check;
  Stop := Offset + Length(S);
  { a slice cannot grow }
  if SliceIndices(FSize, Offset, Stop, 1) <> Length(S) then
    raise EPyValueError.Create('memoryview assignment: lvalue and rvalue ' +
      'have different structures');
  if S <> '' then
    Move(S[1], FBuf[Offset], Length(S));
end;

function TMpSharedMemory.Repr: string;
begin
  Result := 'SharedMemory(' + PythonReprStr(Name) + ', size=' +
    IntToStr(FSize) + ')';
end;

{ ---- shareable list ---- }

{ The memory has the length, the offsets of the items (one more than there
  are items), the items, their formats in 8 bytes each and a byte for each
  that tells what str and bytes were. }

{ type(v) as the key that is missing in a dict }
function TypeKey(const V: TPickleValue): string;
begin
  Result := '<class ''' + MpTypeName(V) + '''>';
end;

function ItemFormat(const V: TPickleValue): string;
var
  N: Integer;
begin
  case V.Kind of
    pkInt: Exit('q');
    pkFloat: Exit('d');
    { seven bytes that do not count, then the bool }
    pkBool: Exit('xxxxxxx?');
    { a None has its mark in another place }
    pkNone: Exit('xxxxxx?x');
    { characters, not bytes, as in Python }
    pkStr: N := Length(SplitChars(V.StringValue));
    pkBytes: N := Length(V.DataValue);
  else
    raise EPyKeyError.Create(TypeKey(V));
  end;
  { the next multiple of 8, so there is always room to grow }
  Result := IntToStr(8 * (N div 8 + 1)) + 's';
end;

function FormatSize(const Fmt: string): Int64;
begin
  Result := 8;
  if Fmt[Length(Fmt)] = 's' then
    Result := StrToInt64(Copy(Fmt, 1, Length(Fmt) - 1));
end;

function RecreationCode(const V: TPickleValue): Byte;
begin
  case V.Kind of
    pkStr: Result := 1;
    pkBytes: Result := 2;
    pkNone: Result := 3;
  else
    Result := 0;
  end;
end;

constructor TMpShareableList.Create(const Sequence: TPickleValue;
  const AName: string);
var
  Formats: TStringArray;
  I: Integer;
  L: TPickleValue;
  Offset: Int64;
begin
  inherited Create;
  { None is a list without items }
  if Sequence.Kind = pkNone then
    L := PickleList
  else
    L := ItemsOf(Sequence);
  FLen := Length(L.Items);
  Formats := nil;
  SetLength(Formats, FLen);
  SetLength(FOffsets, FLen + 1);
  Offset := 0;
  { first find out how much memory is needed }
  for I := 0 to High(L.Items) do
  begin
    Formats[I] := ItemFormat(L.Items[I]);
    Offset := Offset + FormatSize(Formats[I]);
    { where the next one starts }
    FOffsets[I + 1] := Offset;
  end;
  FShm := TMpSharedMemory.Create(AName, True, CodeStart + FLen);
  { the head: length and offsets }
  PInt64(FShm.Buf)^ := FLen;
  Move(FOffsets[0], FShm.Buf[8], 8 * (FLen + 1));
  try
    { then the items, and their formats }
    for I := 0 to High(L.Items) do
      Pack(Formats[I], DataStart + FOffsets[I], L.Items[I]);
    for I := 0 to High(L.Items) do
      SetPacking(I, Formats[I], L.Items[I]);
  except
    {$IFDEF UNIX}
    { else the resource tracker does it at the end }
    if not HasTracker then
      FShm.Unlink;
    {$ENDIF}
    raise;
  end;
end;

procedure TMpShareableList.Attach(const AName: string);
begin
  { an existing one, whose size is not known yet }
  FShm := TMpSharedMemory.Create(AName);
  FLen := Len;
  SetLength(FOffsets, FLen + 1);
  Move(FShm.Buf[8], FOffsets[0], 8 * (FLen + 1));
end;

constructor TMpShareableList.Create(const AName: string);
begin
  inherited Create;
  Attach(AName);
end;

destructor TMpShareableList.Destroy;
begin
  FShm.Free;
  inherited Destroy;
end;

function TMpShareableList.PyType: string;
begin
  Result := 'ShareableList';
end;

function TMpShareableList.GetState: TPickleValue;
begin
  Result := MpArgs([FShm.Name]);
end;

procedure TMpShareableList.SetState(const State: TPickleValue);
begin
  Attach(State.Items[0].StringValue);
end;

function TMpShareableList.Len: Int64;
begin
  if FShm.Buf = nil then
    raise EPyTypeError.Create('a bytes-like object is required, not ' +
      '''NoneType''');
  Result := PInt64(FShm.Buf)^;
end;

function TMpShareableList.DataStart: Int64;
begin
  { the length, and one offset more than items }
  Result := (FLen + 2) * 8;
end;

function TMpShareableList.FormatStart: Int64;
begin
  Result := DataStart + FOffsets[FLen];
end;

function TMpShareableList.CodeStart: Int64;
begin
  Result := FormatStart + FLen * 8;
end;

{ _allocated_offsets[Position], also from the end }
function TMpShareableList.PyOffset(Position: Int64): Int64;
begin
  if Position < 0 then
    Position := Position + FLen + 1;
  if (Position < 0) or (Position > FLen) then
    { the caller gives the text }
    raise EPyIndexError.Create('');
  Result := FOffsets[Position];
end;

function TMpShareableList.GetPacking(Position: Int64): string;
var
  B: array[0..8] of Char;
begin
  if Position < 0 then
    Position := Position + FLen;
  if (Position < 0) or (Position >= FLen) then
    raise EPyIndexError.Create('Requested position out of range.');
  { raises an error after Close }
  Len;
  { the format may fill all eight bytes }
  B[8] := #0;
  Move(FShm.Buf[FormatStart + Position * 8], B[0], 8);
  Result := PChar(@B[0]);
end;

procedure TMpShareableList.SetPacking(Position: Int64; const Fmt: string;
  const V: TPickleValue);
var
  B: array[0..7] of Char;
begin
  { the rest are zeros }
  FillChar(B, SizeOf(B), 0);
  Move(Fmt[1], B[0], Length(Fmt));
  Move(B[0], FShm.Buf[FormatStart + Position * 8], 8);
  FShm.Buf[CodeStart + Position] := RecreationCode(V);
end;

procedure TMpShareableList.Pack(const Fmt: string; Offset: Int64;
  const V: TPickleValue);
var
  N: Int64;
  S: RawByteString;
  D: Double;
begin
  FillChar(FShm.Buf[Offset], FormatSize(Fmt), 0);
  case Fmt[Length(Fmt)] of
    'q':
      begin
        if not BigTryToInt64(V.IntValue, N) then
          raise EMpOtherError.CreateNamed('error', '''q'' format requires ' +
            '-9223372036854775808 <= number <= 9223372036854775807');
        PInt64(@FShm.Buf[Offset])^ := N;
      end;
    'd':
      begin
        D := V.FloatValue;
        Move(D, FShm.Buf[Offset], 8);
      end;
    { the bool is the last of the eight bytes }
    '?': FShm.Buf[Offset + 7] := Ord(V.BoolValue);
    's':
      begin
        S := MpText(V);
        { in UTF-8 a text can be longer than its room }
        N := Min(Int64(Length(S)), FormatSize(Fmt));
        if N > 0 then
          Move(S[1], FShm.Buf[Offset], N);
      end;
  end;
end;

function TMpShareableList.GetItem(I: Int64): TPickleValue;
var
  Fmt: string;
  Offset: Int64;
  S: RawByteString;
begin
  if I < 0 then
    I := I + FLen;
  try
    Offset := DataStart + PyOffset(I);
    Fmt := GetPacking(I);
  except
    on EPyIndexError do
      raise EPyIndexError.Create('index out of range');
  end;
  { PyOffset has taken it from the end once more }
  if I < 0 then
    raise EPyIndexError.Create('index out of range');
  case Fmt[Length(Fmt)] of
    'q': Result := PickleInt(PInt64(@FShm.Buf[Offset])^);
    'd': Result := PickleFloat(PDouble(@FShm.Buf[Offset])^);
    '?': Result := PickleBool(FShm.Buf[Offset + 7] <> 0);
    's':
      begin
        S := FShm.ReadBytes(Offset, FormatSize(Fmt));
        { the zeros at the end only fill it up }
        while (S <> '') and (S[Length(S)] = #0) do
          SetLength(S, Length(S) - 1);
        { this byte tells bytes from str }
        if FShm.Buf[CodeStart + I] = 1 then
          Result := PickleStr(S)
        else
          Result := MpBytes(S);
      end;
  else
    Result := PickleNone;
  end;
end;

procedure TMpShareableList.SetItem(I: Int64; const V: TPickleValue);
var
  Fmt: string;
  Offset, Room: Int64;
begin
  if I < 0 then
    I := I + FLen;
  try
    Offset := PyOffset(I);
    Fmt := GetPacking(I);
  except
    on EPyIndexError do
      raise EPyIndexError.Create('assignment index out of range');
  end;
  if I < 0 then
    raise EPyIndexError.Create('assignment index out of range');
  if V.Kind in [pkStr, pkBytes] then
  begin
    { the room of an item never changes }
    Room := FOffsets[I + 1] - Offset;
    if Length(MpText(V)) > Room then
      raise EPyValueError.Create('bytes/str item exceeds available ' +
        'storage');
    { it was a number before }
    if Fmt[Length(Fmt)] <> 's' then
      Fmt := IntToStr(Room) + 's';
  end
  else
    Fmt := ItemFormat(V);
  SetPacking(I, Fmt, V);
  Pack(Fmt, DataStart + Offset, V);
end;

function TMpShareableList.GetFormat: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to FLen - 1 do
    Result := Result + GetPacking(I);
end;

function TMpShareableList.AsList: TPickleValue;
var
  I: Integer;
begin
  Result := PickleList;
  for I := 0 to FLen - 1 do
    PickleListAppend(Result, GetItem(I));
end;

function TMpShareableList.Repr: string;
begin
  Result := 'ShareableList(' + MpRepr(AsList) + ', name=' +
    PythonReprStr(FShm.Name) + ')';
end;

function TMpShareableList.CountOf(const V: TPickleValue): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to FLen - 1 do
    if MpEqual(V, GetItem(I)) then
      Inc(Result);
end;

function TMpShareableList.IndexOf(const V: TPickleValue): Integer;
begin
  for Result := 0 to FLen - 1 do
    if MpEqual(V, GetItem(Result)) then
      Exit;
  raise EPyValueError.Create(MpRepr(V) + ' not in this container');
end;

procedure InitStructs; forward;
procedure DoneStructs; forward;

procedure InitMemory;
begin
  SharedHeap := TSharedHeap.Create;
  MpRegisterClass(TArena);
  MpRegisterClass(TMpBuffer);
  MpRegisterClass(TMpBarrier);
  MpRegisterClass(TMpRawValue);
  MpRegisterClass(TMpRawArray);
  MpRegisterClass(TMpValue);
  MpRegisterClass(TMpArray);
  MpRegisterClass(TMpSharedMemory);
  MpRegisterClass(TMpShareableList);
  InitStructs;
end;

procedure DoneMemory;
var
  I: Integer;
begin
  for I := 0 to High(SharedHeap.FArenas) do
    { forked children have none of their own yet }
    SharedHeap.FArenas[I].Free;
  FreeAndNil(SharedHeap);
  DoneStructs;
end;
