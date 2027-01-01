{ managers.py: pools as shared objects, and SharedMemoryManager }

{ ---- a pool in the server ---- }

type
  TManagedPool = class(TMpManaged)
  private
    FPool: TMpPool;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function CallNew(const Method: string; const Args, Kwds: TPickleValue;
      out TypeId: string): TMpManaged; override;
    function Value: TPickleValue; override;
    function Repr: string; override;
  end;

  { what its methods give: an AsyncResult or an iterator }
  TManagedJob = class(TMpManaged)
  private
    FJob: TMpPoolJob;
    FLock: TThrLock;
  public
    constructor CreateJob(AJob: TMpPoolJob);
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Repr: string; override;
  end;

{ an argument by its place or its name }
function ArgOr(const Args, Kwds: TPickleValue; I: Integer;
  const Name: string; const Default_: TPickleValue): TPickleValue;
var
  K: Integer;
begin
  Result := Arg(Args, I, Default_);
  K := FindKey(Kwds, PickleStr(Name));
  if K >= 0 then
    Result := Kwds.DictValues[K];
end;

function IntOr(const V: TPickleValue; Default_: Int64): Int64;
begin
  Result := Default_;
  if V.Kind <> pkNone then
    Result := MpInt(V);
end;

constructor TManagedPool.Create(const Args, Kwds: TPickleValue);
var
  Init: TMpCallable;
  Initargs: TPickleValue;
  N: Integer;
begin
  inherited Create(Args, Kwds);
  Init := FunctionOf(ArgOr(Args, Kwds, 1, 'initializer', PickleNone));
  Initargs := ArgOr(Args, Kwds, 2, 'initargs', PickleTuple);
  N := IntOr(ArgOr(Args, Kwds, 0, 'processes', PickleNone), MP_CPUS);
  FPool := TMpPool.CreateTuple(N, Init, Initargs,
    IntOr(ArgOr(Args, Kwds, 3, 'maxtasksperchild', PickleNone), 0), nil);
end;

destructor TManagedPool.Destroy;
begin
  FPool.Free;
  inherited Destroy;
end;

function TManagedPool.Exposed: TStringArray;
begin
  Result := ['apply', 'apply_async', 'close', 'imap', 'imap_unordered',
    'join', 'map', 'map_async', 'starmap', 'starmap_async', 'terminate'];
end;

function TManagedPool.Value: TPickleValue;
begin
  raise EPyNotImplementedError.Create('pool objects cannot be passed ' +
    'between processes or pickled');
  Result := PickleNone;
end;

function TManagedPool.Repr: string;
begin
  Result := FPool.Repr;
end;

function TManagedPool.CallNew(const Method: string; const Args,
  Kwds: TPickleValue; out TypeId: string): TMpManaged;
var
  Fn: TMpCallable;
  Items, Chunk, K: TPickleValue;
  Job: TMpPoolJob;
begin
  TypeId := 'AsyncResult';
  case Method of
    'apply_async', 'map_async', 'starmap_async': ;
    'imap', 'imap_unordered': TypeId := 'Iterator';
  else
    Exit(nil);
  end;
  Fn := FunctionOf(Arg(Args, 0));
  Items := ArgOr(Args, Kwds, 1, 'iterable', PickleTuple);
  Chunk := ArgOr(Args, Kwds, 2, 'chunksize', PickleNone);
  case Method of
    'apply_async':
      begin
        K := ArgOr(Args, Kwds, 2, 'kwds', PickleDict);
        Job := FPool.DoApply(Fn, Items, K, nil, nil);
      end;
    'map_async': Job := FPool.DoMap(TASK_MAP, Fn, Items, IntOr(Chunk, 0),
        nil, nil);
    'starmap_async': Job := FPool.DoMap(TASK_STARMAP, Fn, Items,
        IntOr(Chunk, 0), nil, nil);
  else
    Job := FPool.DoIMap(Fn, Items, nil, IntOr(Chunk, 1),
      Method = 'imap_unordered');
  end;
  Result := TManagedJob.CreateJob(Job);
end;

function TManagedPool.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  Job: TMpManaged;
  TypeId: string;
begin
  Result := PickleNone;
  case Method of
    'apply', 'map', 'starmap':
      begin
        Job := CallNew(Method + '_async', Args, Kwds, TypeId);
        try
          Result := TMpAsyncResult(TManagedJob(Job).FJob).Get;
        finally
          Job.Free;
        end;
      end;
    'close': FPool.Close;
    'terminate': FPool.Terminate;
    'join': FPool.Join;
  end;
end;

constructor TManagedJob.CreateJob(AJob: TMpPoolJob);
begin
  inherited Create(PickleTuple, PickleDict);
  FJob := AJob;
  FLock := TThrLock.Create;
end;

destructor TManagedJob.Destroy;
begin
  FJob.Free;
  FLock.Free;
  inherited Destroy;
end;

function TManagedJob.Exposed: TStringArray;
begin
  if FJob is TMpAsyncResult then
    Result := ['get', 'ready', 'successful', 'wait']
  else
    Result := ['__next__', 'send', 'throw', 'close'];
end;

function TManagedJob.Repr: string;
begin
  if FJob is TMpAsyncResult then
    Result := TMpAsyncResult(FJob).Repr
  else if TMpIMapIterator(FJob).FChunked then
    Result := '<generator object Pool.imap.<locals>.<genexpr> at 0x' +
      LowerCase(HexStr(PtrUInt(Self), 12)) + '>'
  else if TMpIMapIterator(FJob).FUnordered then
    Result := '<multiprocessing.pool.IMapUnorderedIterator object at 0x' +
      LowerCase(HexStr(PtrUInt(Self), 12)) + '>'
  else
    Result := '<multiprocessing.pool.IMapIterator object at 0x' +
      LowerCase(HexStr(PtrUInt(Self), 12)) + '>';
end;

function TManagedJob.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  R: TMpAsyncResult;
  Timeout: Double;
  More: Boolean;
begin
  Result := PickleNone;
  if FJob is TMpAsyncResult then
  begin
    R := TMpAsyncResult(FJob);
    Timeout := TimeoutArg(MpArgs([@Kwds]), 1);
    if Method[1] in ['g', 'w'] then
      Timeout := TimeoutArg(Args, 0);
    case Method of
      'get': Result := R.Get(Timeout);
      'ready': Result := PickleBool(R.Ready);
      'successful': Result := PickleBool(R.Successful);
      'wait': R.Wait(Timeout);
    end;
    Exit;
  end;
  if Method <> '__next__' then
    Exit(inherited Call(Method, Args, Kwds));
  { two clients must not take the same value }
  FLock.Acquire;
  try
    More := TMpIMapIterator(FJob).Next(Result);
  finally
    FLock.Release;
  end;
  if not More then
    raise EMpOtherError.CreateNamed('StopIteration', '');
end;

{ ---- its proxies ---- }

function TMpAsyncResultProxy.Ready: Boolean;
begin
  Result := Call('ready', []).BoolValue;
end;

function TMpAsyncResultProxy.Successful: Boolean;
begin
  Result := Call('successful', []).BoolValue;
end;

procedure TMpAsyncResultProxy.Wait(Timeout: Double);
var
  T: TPickleValue;
begin
  T := NoneOr(Timeout);
  Call('wait', [@T]);
end;

function TMpAsyncResultProxy.Get(Timeout: Double): TPickleValue;
var
  T: TPickleValue;
begin
  T := NoneOr(Timeout);
  Result := Call('get', [@T]);
end;

function TMpPoolProxy.PyType: string;
begin
  Result := 'PoolProxy';
end;

function TMpPoolProxy.CallMap(const Method: string; Func: TMpFunc;
  const Items: TPickleValue; ChunkSize: Int64): TPickleValue;
var
  F, Chunk: TPickleValue;
begin
  F := FunctionName(FuncCallable(Func));
  Chunk := PickleNone;
  if ChunkSize <> 0 then
    Chunk := PickleInt(ChunkSize);
  Result := Call(Method, [@F, @Items, @Chunk]);
end;

function TMpPoolProxy.Apply(Func: TMpFunc; const Args: TPickleValue):
  TPickleValue;
var
  F: TPickleValue;
begin
  F := FunctionName(FuncCallable(Func));
  Result := Call('apply', [@F, @Args]);
end;

function TMpPoolProxy.Apply(Func: TMpKwFunc; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  F: TPickleValue;
begin
  F := FunctionName(KwCallable(Func));
  Result := Call('apply', [@F, @Args, @Kwds]);
end;

function TMpPoolProxy.ApplyAsync(Func: TMpFunc; const Args: TPickleValue):
  TMpAsyncResultProxy;
var
  F: TPickleValue;
begin
  F := FunctionName(FuncCallable(Func));
  Result := TMpAsyncResultProxy(MpObj(Call('apply_async', [@F, @Args])));
end;

function TMpPoolProxy.ApplyAsync(Func: TMpKwFunc; const Args,
  Kwds: TPickleValue): TMpAsyncResultProxy;
var
  F: TPickleValue;
begin
  F := FunctionName(KwCallable(Func));
  Result := TMpAsyncResultProxy(MpObj(Call('apply_async', [@F, @Args,
    @Kwds])));
end;

function TMpPoolProxy.Map(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64): TPickleValue;
begin
  Result := CallMap('map', Func, Items, ChunkSize);
end;

function TMpPoolProxy.MapAsync(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64): TMpAsyncResultProxy;
begin
  Result := TMpAsyncResultProxy(MpObj(CallMap('map_async', Func, Items,
    ChunkSize)));
end;

function TMpPoolProxy.StarMap(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64): TPickleValue;
begin
  Result := CallMap('starmap', Func, Items, ChunkSize);
end;

function TMpPoolProxy.StarMapAsync(Func: TMpFunc;
  const Items: TPickleValue; ChunkSize: Int64): TMpAsyncResultProxy;
begin
  Result := TMpAsyncResultProxy(MpObj(CallMap('starmap_async', Func, Items,
    ChunkSize)));
end;

function TMpPoolProxy.IMap(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64): TMpIteratorProxy;
begin
  Result := TMpIteratorProxy(MpObj(CallMap('imap', Func, Items,
    ChunkSize)));
end;

function TMpPoolProxy.IMapUnordered(Func: TMpFunc;
  const Items: TPickleValue; ChunkSize: Int64): TMpIteratorProxy;
begin
  Result := TMpIteratorProxy(MpObj(CallMap('imap_unordered', Func, Items,
    ChunkSize)));
end;

procedure TMpPoolProxy.Close;
begin
  Call('close', []);
end;

procedure TMpPoolProxy.Terminate;
begin
  Call('terminate', []);
end;

procedure TMpPoolProxy.Join;
begin
  Call('join', []);
end;

{ ---- shared memory ---- }

constructor TMpSharedMemoryServer.Create(const AAddress: TPickleValue;
  const AAuthkey: RawByteString);
begin
  inherited Create(AAddress, AAuthkey);
  FSegments := TStringList.Create;
  Debug('SharedMemoryServer started by pid ' + IntToStr(CurrentPid));
end;

destructor TMpSharedMemoryServer.Destroy;
begin
  { its threads may still need it }
  if FThreads.Count = 0 then
    FSegments.Free;
  inherited Destroy;
end;

{ the caller has FLock }
procedure TMpSharedMemoryServer.DestroySegment(const AName: string);
var
  I: Integer;
  M: TMpSharedMemory;
begin
  Debug(Format('Destroy segment %s in pid %d', [PythonReprStr(AName),
    CurrentPid]));
  I := FSegments.IndexOf(AName);
  if I < 0 then
    raise EPyValueError.Create('list.remove(x): x not in list');
  FSegments.Delete(I);
  M := TMpSharedMemory.Create(AName);
  try
    M.Close;
    M.Unlink;
  finally
    M.Free;
  end;
end;

function TMpSharedMemoryServer.PublicCall(C: TMpConnection;
  const Name: string; const Args, Kwds: TPickleValue): TPickleValue;
var
  I: Integer;
begin
  Result := PickleNone;
  FLock.Acquire;
  try
    case Name of
      'track_segment':
        begin
          Debug(Format('Register segment %s in pid %d', [
            MpRepr(Arg(Args, 0)), CurrentPid]));
          FSegments.Add(MpText(Arg(Args, 0)));
          Exit;
        end;
      'release_segment':
        begin
          DestroySegment(MpText(Arg(Args, 0)));
          Exit;
        end;
      'list_segments':
        begin
          Result := PickleList;
          for I := 0 to FSegments.Count - 1 do
            PickleListAppend(Result, PickleStr(FSegments[I]));
          Exit;
        end;
      'shutdown':
        while FSegments.Count > 0 do
          DestroySegment(FSegments[0]);
    end;
  finally
    FLock.Release;
  end;
  Result := inherited PublicCall(C, Name, Args, Kwds);
end;

constructor TMpSharedMemoryManager.Create(const AAddress: TPickleValue;
  const AAuthkey: RawByteString; ACtx: TMpContext;
  ShutdownTimeout: Double; const ASerializer: string);
begin
  {$IFDEF UNIX}
  { before the new process, so that both have the same one }
  MpTrackerEnsureRunning;
  {$ENDIF}
  inherited Create(AAddress, AAuthkey, ACtx, ShutdownTimeout, ASerializer);
  Debug('SharedMemoryManager created by pid ' + IntToStr(CurrentPid));
end;

destructor TMpSharedMemoryManager.Destroy;
begin
  Debug('SharedMemoryManager.__del__ by pid ' + IntToStr(CurrentPid));
  inherited Destroy;
end;

function TMpSharedMemoryManager.PyType: string;
begin
  Result := 'SharedMemoryManager';
end;

function TMpSharedMemoryManager.ServerClass: TMpServerClass;
begin
  Result := TMpSharedMemoryServer;
end;

function TMpSharedMemoryManager.HasType(const TypeId: string): Boolean;
begin
  { not the types of SyncManager }
  Result := FindManaged(TypeId) >= SyncTypes;
end;

procedure TMpSharedMemoryManager.NeedInitial(ForServer: Boolean);
begin
  if ForServer and (FState.FValue = msStarted) then
    raise EMpProcessError.Create('Already started SharedMemoryServer');
  if ForServer and (FState.FValue = msShutdown) then
    raise EMpProcessError.Create('SharedMemoryManager has shut down');
  inherited NeedInitial(ForServer);
end;

function TMpSharedMemoryManager.SharedMemory(Size: Int64): TMpSharedMemory;
var
  C: TMpConnection;
begin
  { first the connection, so that nothing is left if there is no server }
  C := ManagerClient(FAddress, FAuthkey, FSerializer);
  try
    Result := TMpSharedMemory.Create('', True, Size);
    try
      DispatchCall(C, 'track_segment', MpArgs([Result.Name]), PickleDict);
    except
      Result.Unlink;
      Result.Free;
      raise;
    end;
  finally
    C.Free;
  end;
end;

function TMpSharedMemoryManager.ShareableList(const Sequence: TPickleValue):
  TMpShareableList;
var
  C: TMpConnection;
begin
  C := ManagerClient(FAddress, FAuthkey, FSerializer);
  try
    Result := TMpShareableList.Create(Sequence);
    try
      DispatchCall(C, 'track_segment', MpArgs([Result.Shm.Name]),
        PickleDict);
    except
      Result.Shm.Unlink;
      Result.Free;
      raise;
    end;
  finally
    C.Free;
  end;
end;

function TMpSharedMemoryManager.ListSegments: TStringArray;
var
  L: TPickleValue;
  I: Integer;
begin
  L := Ask('list_segments', []);
  Result := nil;
  SetLength(Result, Length(L.Items));
  for I := 0 to High(Result) do
    Result[I] := MpText(L.Items[I]);
end;

procedure TMpSharedMemoryManager.ReleaseSegment(const AName: string);
begin
  Ask('release_segment', [AName]);
end;

procedure InitManaged;
begin
  MpRegisterManaged('Pool', TManagedPool, TMpPoolProxy);
  { no class: these are only made by the methods of a pool }
  MpRegisterManaged('AsyncResult', TMpManagedClass(nil),
    TMpAsyncResultProxy);
  SyncTypes := Length(ManagedTypes);
end;
