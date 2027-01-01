{ managers.py, with what it takes from queue.py, threading.py and array }

type
  TManagedType = record
    TypeId: string;
    Cls: TMpManagedClass;
    Factory: TMpFactory;
    Proxy: TMpProxyClass;
  end;

  { the connection of a thread to a server }
  TThreadConnection = record
    Thread: QWord;
    Connection: TMpConnection;
  end;

  { BaseProxy._address_to_local }
  TLocalState = class
    Address: TPickleValue;
    Serials: array of Int64;
    Connections: array of TThreadConnection;
  end;

  { the long of C }
  TCLong = {$IFDEF WINDOWS} LongInt {$ELSE} Int64 {$ENDIF};

var
  ManagedTypes: array of TManagedType;
  LocalStates: array of TLocalState;
  { those of SyncManager come first }
  SyncTypes: Integer = 0;
  NextSerial: Int64 = 1;
  { of this process }
  CurrentServer: TMpServer = nil;

{ ---- the types ---- }

function FindManaged(const TypeId: string): Integer;
begin
  for Result := 0 to High(ManagedTypes) do
    if ManagedTypes[Result].TypeId = TypeId then
      { found, so Result is its place }
      Exit;
  Result := -1;
end;

procedure AddManaged(const T: TManagedType);
var
  I: Integer;
begin
  I := FindManaged(T.TypeId);
  if I < 0 then
  { a new name; else the old one is replaced }
  begin
    I := Length(ManagedTypes);
    SetLength(ManagedTypes, I + 1);
  end;
  ManagedTypes[I] := T;
  if T.Proxy = nil then
    { the general one, which only has Call }
    ManagedTypes[I].Proxy := TMpProxy
  else
    MpRegisterClass(T.Proxy);
end;

procedure MpRegisterManaged(const TypeId: string; AClass: TMpManagedClass;
  AProxy: TMpProxyClass);
var
  T: TManagedType;
begin
  T.TypeId := TypeId;
  T.Cls := AClass;
  T.Factory := nil;
  T.Proxy := AProxy;
  AddManaged(T);
end;

procedure MpRegisterManaged(const TypeId: string; AFactory: TMpFactory;
  AProxy: TMpProxyClass);
var
  T: TManagedType;
begin
  T.TypeId := TypeId;
  T.Cls := nil;
  T.Factory := AFactory;
  T.Proxy := AProxy;
  AddManaged(T);
end;

function ProxyClassOf(const TypeId: string): TMpProxyClass;
var
  I: Integer;
begin
  I := FindManaged(TypeId);
  Result := TMpProxy;
  if I >= 0 then
    Result := ManagedTypes[I].Proxy;
end;

{ ---- requests ---- }

{ RemoteError.__str__ }
function RemoteText(const S: string): string;
begin
  { as Python shows an error from another process }
  Result := LineEnding + StringOfChar('-', 75) + LineEnding + S +
    StringOfChar('-', 75);
end;

{ the exception for an answer that is not #RETURN }
function AnswerError(const Reply: TPickleValue): Exception;
var
  Kind: string;
  V: TPickleValue;
begin
  Kind := MpText(Reply.Items[0]);
  V := Reply.Items[1];
  { an exception that a method raised, so it is made again here }
  if Kind = '#ERROR' then
    Result := ExcFromValue(V)
  { an error of the server itself }
  else if Kind = '#TRACEBACK' then
    Result := EMpRemoteError.Create(RemoteText(MpText(V)))
  else if Kind = '#UNSERIALIZABLE' then
    Result := EMpRemoteError.Create(RemoteText('Unserializable message: ' +
      MpText(V) + LineEnding))
  else
    Result := EPyValueError.Create('Unrecognized message type ' +
      PythonReprStr(Kind));
end;

function IsReturn(const Reply: TPickleValue): Boolean;
begin
  Result := MpText(Reply.Items[0]) = '#RETURN';
end;

function DispatchCall(C: TMpConnection; const Name: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  Reply: TPickleValue;
begin
  { nil for the id: this is for the server, not for an object }
  C.Send(MpArgs([nil, Name, @Args, @Kwds]));
  Reply := C.Recv;
  if not IsReturn(Reply) then
    raise AnswerError(Reply);
  Result := Reply.Items[1];
end;

{ a connection on which both sides use the serializer }
function ManagerClient(const Address: TPickleValue;
  const Authkey: RawByteString; const Serializer: string): TMpConnection;
begin
  Result := MpClient(Address, '', Authkey);
  Result.FSerializer := Serializer;
end;

{ with a connection for this request alone }
function AskServer(const Address: TPickleValue;
  const Authkey: RawByteString; const Serializer, Name: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  C: TMpConnection;
begin
  C := ManagerClient(Address, Authkey, Serializer);
  try
    Result := DispatchCall(C, Name, Args, Kwds);
  finally
    C.Free;
  end;
end;

{ ---- objects in the server ---- }

constructor TMpManaged.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create;
end;

function TMpManaged.Exposed: TStringArray;
begin
  Result := nil;
end;

function TMpManaged.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  raise EPyAttributeError.Create('''' + ClassName + ''' object has no ' +
    'attribute ''' + Method + '''');
  { never reached, but the compiler wants a result }
  Result := PickleNone;
end;

function TMpManaged.CallNew(const Method: string; const Args,
  Kwds: TPickleValue; out TypeId: string): TMpManaged;
begin
  TypeId := '';
  Result := nil;
end;

function TMpManaged.Value: TPickleValue;
begin
  raise EPyTypeError.Create('cannot pickle ''' + ClassName + ''' object');
  Result := PickleNone;
end;

function TMpManaged.Repr: string;
begin
  Result := Format('<%s object at 0x%s>', [ClassName,
    LowerCase(HexStr(PtrUInt(Self), 12))]);
{ the address is good enough as a number for the text }
end;

{ the argument I, or Default_ }
function Arg(const Args: TPickleValue; I: Integer;
  const Default_: TPickleValue): TPickleValue;
begin
  Result := Default_;
  if I < Length(Args.Items) then
    Result := Args.Items[I];
end;

function Arg(const Args: TPickleValue; I: Integer): TPickleValue;
begin
  if I >= Length(Args.Items) then
    raise EPyTypeError.Create(Format('expected at least %d argument%s, ' +
      'got %d', [I + 1, Copy('s', 1, Ord(I > 0)), Length(Args.Items)]));
  Result := Args.Items[I];
end;

{ None is MP_NONE }
function TimeoutArg(const Args: TPickleValue; I: Integer): Double;
var
  V: TPickleValue;
begin
  V := Arg(Args, I, PickleNone);
  Result := MP_NONE;
  if V.Kind <> pkNone then
    Result := MpFloat(V);
end;

{ iter(V) }
function Iterated(const V: TPickleValue): TPickleValue;
begin
  if V.Kind in [pkList, pkTuple, pkSet, pkFrozenSet, pkDict, pkBytes,
    { the elements as a list }
    pkByteArray, pkStr] then
    Result := ItemsOf(V)
  else
    raise EPyTypeError.Create('''' + MpTypeName(V) +
      ''' object is not iterable');
end;

{ ---- list ---- }

type
  { the types of data; one call after the other }
  TManagedData = class(TMpManaged)
  protected
    FLock: TThrLock;
    FValue: TPickleValue;
    function DoCall(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; virtual; abstract;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Value: TPickleValue; override;
    function Repr: string; override;
  end;

  TManagedList = class(TManagedData)
  private
    function Index(const V: TPickleValue; const Error: string): Integer;
    procedure Sort(Descending: Boolean);
    procedure SetSlice(const S, V: TPickleValue; Remove: Boolean);
  protected
    function DoCall(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function TypeText: string; virtual;
    { what is stored for V }
    function Stored(const V: TPickleValue): TPickleValue; virtual;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    function Exposed: TStringArray; override;
  end;

  TManagedDict = class(TManagedData)
  private
    function Key(const K: TPickleValue): Integer;
    procedure Put(const K, V: TPickleValue);
    function Take(I: Integer): TPickleValue;
    procedure Update(const V: TPickleValue);
  protected
    function DoCall(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    function Exposed: TStringArray; override;
    function CallNew(const Method: string; const Args, Kwds: TPickleValue;
      out TypeId: string): TMpManaged; override;
  end;

  TManagedIterator = class(TManagedData)
  private
    FDict: TManagedDict;
    FPos, FSize: Integer;
  protected
    function DoCall(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
  public
    function Exposed: TStringArray; override;
    function Value: TPickleValue; override;
    function Repr: string; override;
  end;

  TManagedNamespace = class(TManagedData)
  protected
    function DoCall(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    function Exposed: TStringArray; override;
    function Repr: string; override;
  end;

  TManagedValue = class(TManagedData)
  private
    FCode: TPickleValue;
  protected
    function DoCall(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    function Exposed: TStringArray; override;
    function Repr: string; override;
  end;

  TManagedArray = class(TManagedList)
  private
    FCode: Char;
  protected
    function TypeText: string; override;
    function Stored(const V: TPickleValue): TPickleValue; override;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    function Exposed: TStringArray; override;
    function Repr: string; override;
  end;

constructor TManagedData.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  { the calls of different clients come at the same time }
  FLock := TThrLock.Create;
end;

destructor TManagedData.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TManagedData.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  FLock.Acquire;
  try
    Result := DoCall(Method, Args, Kwds);
  finally
    FLock.Release;
  end;
end;

function TManagedData.Value: TPickleValue;
begin
  FLock.Acquire;
  Result := FValue;
  FLock.Release;
end;

function TManagedData.Repr: string;
begin
  Result := MpRepr(Value);
end;

constructor TManagedList.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FValue := PickleList;
  if Length(Args.Items) > 0 then
    { a copy, as the arrays are shared until they change }
    FValue.Items := Copy(Iterated(Args.Items[0]).Items);
end;

function TManagedList.Exposed: TStringArray;
begin
  Result := ['__add__', '__contains__', '__delitem__', '__getitem__',
    '__len__', '__mul__', '__reversed__', '__rmul__', '__setitem__',
    'append', 'count', 'extend', 'index', 'insert', 'pop', 'remove',
    'reverse', 'sort', '__imul__'];
end;

function TManagedList.TypeText: string;
begin
  Result := 'list';
end;

function TManagedList.Stored(const V: TPickleValue): TPickleValue;
begin
  Result := V;
end;

function TManagedList.Index(const V: TPickleValue; const Error: string):
  Integer;
var
  I: Int64;
begin
  { the texts differ between list and array }
  if not (V.Kind in [pkInt, pkBool]) then
    if TypeText = 'array' then
      raise EPyTypeError.Create('array indices must be integers')
    else
      raise EPyTypeError.Create('list indices must be integers or ' +
        'slices, not ' + MpTypeName(V));
  { the value always fits, MpInt has checked it }
  if not BigTryToInt64(BigFromInt64(MpInt(V)), I) then ;
  if I < 0 then
    { from the end }
    I := I + Length(FValue.Items);
  if (I < 0) or (I >= Length(FValue.Items)) then
    raise EPyIndexError.Create(Error);
  Result := I;
end;

{ merge sort, which keeps the order of equal values }
procedure SortValues(var A: array of TPickleValue; Descending: Boolean);
var
  Tmp: array of TPickleValue;

  procedure Part(First, Last: Integer);
  var
    Mid, I, J, K: Integer;
    TakeRight: Boolean;
  begin
    if Last <= First then
      { one element is always in order }
      Exit;
    Mid := (First + Last) div 2;
    { first both halves }
    Part(First, Mid);
    Part(Mid + 1, Last);
    I := First;
    J := Mid + 1;
    { then take the smaller head each time }
    for K := First to Last do
    begin
      if I > Mid then
        TakeRight := True
      else if J > Last then
        TakeRight := False
      else if Descending then
        TakeRight := MpLess(A[I], A[J])
      else
        { the right one only if it is really less, so equal ones keep their
          order }
        TakeRight := MpLess(A[J], A[I]);
      if TakeRight then
      begin
        Tmp[K] := A[J];
        Inc(J);
      end
      else
      begin
        Tmp[K] := A[I];
        Inc(I);
      end;
    end;
    for K := First to Last do
      A[K] := Tmp[K];
  end;

begin
  Tmp := nil;
  SetLength(Tmp, Length(A));
  Part(0, High(A));
end;

procedure TManagedList.Sort(Descending: Boolean);
var
  L: array of TPickleValue;
begin
  L := Copy(FValue.Items);
  { sort a copy, so an error leaves the list as it was }
  SortValues(L, Descending);
  FValue.Items := L;
end;

{ a slice comes as the tuple (start, stop, step) }
procedure ReadSlice(const S: TPickleValue; out Start, Stop, Step: Int64);

  function Bound(I: Integer; Default_: Int64): Int64;
  begin
    { None stands for the default }
    Result := Default_;
    if S.Items[I].Kind <> pkNone then
      Result := MpInt(S.Items[I]);
  end;

begin
  Start := Bound(0, MP_DEFAULT);
  Stop := Bound(1, MP_DEFAULT);
  Step := Bound(2, 1);
end;

function IsSlice(const V: TPickleValue): Boolean;
begin
  Result := (V.Kind = pkTuple) and (Length(V.Items) = 3);
end;

function GetSlice(const L: TPickleValue; const S: TPickleValue):
  TPickleValue;
var
  Start, Stop, Step, N, I: Int64;
begin
  ReadSlice(S, Start, Stop, Step);
  N := SliceIndices(Length(L.Items), Start, Stop, Step);
  Result := PickleList;
  SetLength(Result.Items, N);
  for I := 0 to N - 1 do
    { Start is now the first index that counts }
    Result.Items[I] := L.Items[Start + I * Step];
end;

procedure TManagedList.SetSlice(const S, V: TPickleValue;
  Remove: Boolean);
var
  Start, Stop, Step, N, I: Int64;
  New, R: TPickleValue;
  Gone: array of Boolean;
begin
  ReadSlice(S, Start, Stop, Step);
  { number of elements that are replaced }
  N := SliceIndices(Length(FValue.Items), Start, Stop, Step);
  New := PickleList;
  if not Remove then
    if V.Kind in [pkList, pkTuple, pkDict, pkSet, pkFrozenSet, pkStr,
      pkBytes, pkByteArray] then
      New := ItemsOf(V)
    else
      raise EPyTypeError.Create('must assign iterable to extended slice');
  { with a step each element gets one new value }
  if (Step <> 1) and not Remove then
  begin
    if Length(New.Items) <> N then
      raise EPyValueError.Create(Format('attempt to assign sequence of ' +
        'size %d to extended slice of size %d', [Length(New.Items), N]));
    FValue.Items := Copy(FValue.Items);
    for I := 0 to N - 1 do
      FValue.Items[Start + I * Step] := New.Items[I];
    Exit;
  end;
  Gone := nil;
  { mark what goes away }
  SetLength(Gone, Length(FValue.Items) + 1);
  for I := 0 to N - 1 do
    Gone[Start + I * Step] := True;
  R := PickleList;
  for I := 0 to Length(FValue.Items) do
  begin
    { the new ones come where the slice starts }
    if (I = Start) and not Remove then
      R.Items := Concat(R.Items, New.Items);
    if (I < Length(FValue.Items)) and not Gone[I] then
      PickleListAppend(R, FValue.Items[I]);
  end;
  FValue := R;
end;

function TManagedList.DoCall(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  I, J: Integer;
  N: Int64;
  V: TPickleValue;

  function Find(const X: TPickleValue): Integer;
  begin
    for Result := 0 to High(FValue.Items) do
      if MpEqual(FValue.Items[Result], X) then
        Exit;
    Result := -1;
  end;

  function Flag(const Name: string): Boolean;
  var
    K: Integer;
  begin
    { only given by name }
    K := FindKey(Kwds, PickleStr(Name));
    Result := (K >= 0) and Truth(Kwds.DictValues[K]);
  end;

begin
  Result := PickleNone;
  case Method of
    '__len__': Result := PickleInt(Length(FValue.Items));
    '__getitem__':
      begin
        V := Arg(Args, 0);
        { a slice gives a new list }
        if IsSlice(V) then
          Result := GetSlice(FValue, V)
        else
          Result := FValue.Items[Index(V, TypeText +
            ' index out of range')];
      end;
    '__setitem__':
      begin
        V := Arg(Args, 0);
        if IsSlice(V) then
          SetSlice(V, Arg(Args, 1), False)
        else
        begin
          I := Index(V, TypeText + ' assignment index out of range');
          V := Stored(Arg(Args, 1));
          { the array may be shared with a value that is being sent }
          FValue.Items := Copy(FValue.Items);
          FValue.Items[I] := V;
        end;
      end;
    '__delitem__':
      begin
        { one element or a slice }
        V := Arg(Args, 0);
        if IsSlice(V) then
          SetSlice(V, PickleNone, True)
        else
        begin
          I := Index(V, 'list assignment index out of range');
          FValue.Items := Copy(FValue.Items);
          Delete(FValue.Items, I, 1);
        end;
      end;
    '__contains__': Result := PickleBool(Find(Arg(Args, 0)) >= 0);
    '__add__':
      begin
        V := Arg(Args, 0);
        if V.Kind <> pkList then
          raise EPyTypeError.Create('can only concatenate list (not "' +
            MpTypeName(V) + '") to list');
        Result := PickleList;
        { a new list, this one stays }
        Result.Items := Concat(FValue.Items, V.Items);
      end;
    '__mul__', '__rmul__', '__imul__':
      begin
        N := MpInt(Arg(Args, 0));
        Result := PickleList;
        { 0 and below give an empty list }
        if N > 0 then
        begin
          SetLength(Result.Items, N * Length(FValue.Items));
          for I := 0 to N - 1 do
            for J := 0 to High(FValue.Items) do
              Result.Items[I * Length(FValue.Items) + J] :=
                FValue.Items[J];
        end;
        { only this one changes the list }
        if Method = '__imul__' then
          FValue := Result;
      end;
    '__reversed__', 'reverse':
      begin
        V := PickleList;
        SetLength(V.Items, Length(FValue.Items));
        for I := 0 to High(V.Items) do
          V.Items[I] := FValue.Items[High(V.Items) - I];
        if Method = 'reverse' then
          FValue := V
        else
          Result := V;
      end;
    'append':
      begin
        V := Arg(Args, 0);
        I := Length(FValue.Items);
        { SetLength makes a copy if the array is shared }
        SetLength(FValue.Items, I + 1);
        FValue.Items[I] := V;
      end;
    'extend':
      begin
        V := Iterated(Arg(Args, 0));
        FValue.Items := Concat(FValue.Items, V.Items);
      end;
    'insert':
      begin
        N := MpInt(Arg(Args, 0));
        V := Arg(Args, 1);
        { from the end }
        if N < 0 then
          N := N + Length(FValue.Items);
        { beyond the ends is no error }
        N := EnsureRange(N, 0, Length(FValue.Items));
        FValue.Items := Copy(FValue.Items);
        Insert(V, FValue.Items, N);
      end;
    'pop':
      begin
        { without an index it is the last one }
        V := Arg(Args, 0, PickleInt(-1));
        if FValue.Items = nil then
          raise EPyIndexError.Create('pop from empty list');
        I := Index(V, 'pop index out of range');
        Result := FValue.Items[I];
        FValue.Items := Copy(FValue.Items);
        Delete(FValue.Items, I, 1);
      end;
    'remove':
      begin
        I := Find(Arg(Args, 0));
        if I < 0 then
          raise EPyValueError.Create('list.remove(x): x not in list');
        FValue.Items := Copy(FValue.Items);
        Delete(FValue.Items, I, 1);
      end;
    'index':
      begin
        V := Arg(Args, 0);
        I := Find(V);
        if I < 0 then
          raise EPyValueError.Create(MpRepr(V) + ' is not in list');
        Result := PickleInt(I);
      end;
    'count':
      begin
        V := Arg(Args, 0);
        N := 0;
        for I := 0 to High(FValue.Items) do
          if MpEqual(FValue.Items[I], V) then
            Inc(N);
        Result := PickleInt(N);
      end;
    'sort': Sort(Flag('reverse'));
  end;
end;

{ ---- dict ---- }

procedure NeedHashable(const V: TPickleValue);
var
  I: Integer;
begin
  { these can change, so they cannot be keys }
  if V.Kind in [pkList, pkDict, pkSet, pkByteArray] then
    raise EPyTypeError.Create('unhashable type: ''' + MpTypeName(V) +
      '''');
  { a tuple only if all in it can }
  if V.Kind = pkTuple then
    for I := 0 to High(V.Items) do
      NeedHashable(V.Items[I]);
end;

constructor TManagedDict.Create(const Args, Kwds: TPickleValue);
var
  I: Integer;
begin
  inherited Create(Args, Kwds);
  FValue := PickleDict;
  if Length(Args.Items) > 0 then
    Update(Args.Items[0]);
  { names in the call become keys }
  for I := 0 to High(Kwds.Keys) do
    Put(Kwds.Keys[I], Kwds.DictValues[I]);
end;

function TManagedDict.Exposed: TStringArray;
begin
  Result := ['__contains__', '__delitem__', '__getitem__', '__iter__',
    '__len__', '__setitem__', 'clear', 'copy', 'get', 'items', 'keys',
    'pop', 'popitem', 'setdefault', 'update', 'values'];
end;

function TManagedDict.Key(const K: TPickleValue): Integer;
begin
  NeedHashable(K);
  Result := FindKey(FValue, K);
end;

{ The arrays of FValue may be shared with a value that is being sent, so
  they are copied before a change. }
procedure TManagedDict.Put(const K, V: TPickleValue);
var
  I: Integer;
begin
  I := Key(K);
  if I < 0 then
  begin
    I := Length(FValue.Keys);
    SetLength(FValue.Keys, I + 1);
    SetLength(FValue.DictValues, I + 1);
    FValue.Keys[I] := K;
  end
  { the arrays must not change for others }
  else
    FValue.DictValues := Copy(FValue.DictValues);
  FValue.DictValues[I] := V;
end;

function TManagedDict.Take(I: Integer): TPickleValue;
begin
  { before it is gone }
  Result := FValue.DictValues[I];
  FValue.Keys := Copy(FValue.Keys);
  FValue.DictValues := Copy(FValue.DictValues);
  Delete(FValue.Keys, I, 1);
  Delete(FValue.DictValues, I, 1);
end;

procedure TManagedDict.Update(const V: TPickleValue);
var
  I: Integer;
  L, P: TPickleValue;
begin
  { another dict }
  if V.Kind = pkDict then
  begin
    for I := 0 to High(V.Keys) do
      Put(V.Keys[I], V.DictValues[I]);
    Exit;
  end;
  { or pairs of key and value }
  L := Iterated(V);
  for I := 0 to High(L.Items) do
  begin
    P := L.Items[I];
    if not (P.Kind in [pkList, pkTuple, pkStr, pkBytes, pkSet, pkFrozenSet,
      pkDict, pkByteArray]) then
      raise EPyTypeError.Create(Format('cannot convert dictionary update ' +
        'sequence element #%d to a sequence', [I]));
    { each pair can be any sequence with two elements }
    P := ItemsOf(P);
    if Length(P.Items) <> 2 then
      raise EPyValueError.Create(Format('dictionary update sequence ' +
        'element #%d has length %d; 2 is required', [I,
        Length(P.Items)]));
    Put(P.Items[0], P.Items[1]);
  end;
end;

function TManagedDict.DoCall(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  I: Integer;
  K: TPickleValue;

  function Need: Integer;
  begin
    Result := Key(K);
    if Result < 0 then
      raise EPyKeyError.Create(MpRepr(K));
  end;

begin
  Result := PickleNone;
  case Method of
    '__len__': Result := PickleInt(Length(FValue.Keys));
    '__contains__': Result := PickleBool(Key(Arg(Args, 0)) >= 0);
    '__getitem__':
      begin
        K := Arg(Args, 0);
        Result := FValue.DictValues[Need];
      end;
    '__setitem__': Put(Arg(Args, 0), Arg(Args, 1));
    '__delitem__':
      begin
        K := Arg(Args, 0);
        Take(Need);
      end;
    'clear': FValue := PickleDict;
    'copy': Result := FValue;
    'get':
      begin
        I := Key(Arg(Args, 0));
        if I >= 0 then
          Result := FValue.DictValues[I]
        else
          Result := Arg(Args, 1, PickleNone);
      end;
    'keys', 'values':
      begin
        Result := PickleList;
        if Method = 'keys' then
          Result.Items := Copy(FValue.Keys)
        else
          Result.Items := Copy(FValue.DictValues);
      end;
    'items':
      begin
        Result := PickleList;
        for I := 0 to High(FValue.Keys) do
          PickleListAppend(Result, MpArgs([@FValue.Keys[I],
            @FValue.DictValues[I]]));
      end;
    'pop':
      begin
        K := Arg(Args, 0);
        { with a default a missing key is no error }
        if (Length(Args.Items) > 1) and (Key(K) < 0) then
          Result := Args.Items[1]
        else
          Result := Take(Need);
      end;
    'popitem':
      begin
        I := High(FValue.Keys);
        if I < 0 then
          raise EPyKeyError.Create('''popitem(): dictionary is empty''');
        Result := MpArgs([@FValue.Keys[I], @FValue.DictValues[I]]);
        Take(I);
      end;
    'setdefault':
      begin
        K := Arg(Args, 0);
        { only if it is not there yet }
        if Key(K) < 0 then
          Put(K, Arg(Args, 1, PickleNone));
        Result := FValue.DictValues[Key(K)];
      end;
    'update':
      begin
        { first the dict or the pairs, then the names }
        if Length(Args.Items) > 0 then
          Update(Args.Items[0]);
        for I := 0 to High(Kwds.Keys) do
          Put(Kwds.Keys[I], Kwds.DictValues[I]);
      end;
  end;
end;

function TManagedDict.CallNew(const Method: string; const Args,
  Kwds: TPickleValue; out TypeId: string): TMpManaged;
var
  R: TManagedIterator;
begin
  TypeId := '';
  Result := nil;
  { the only method that gives a new object }
  if Method <> '__iter__' then
    Exit;
  TypeId := 'Iterator';
  R := TManagedIterator.Create(Args, Kwds);
  R.FDict := Self;
  { a copy of now, also if the dict changes later }
  R.FValue := Value;
  R.FSize := Length(R.FValue.Keys);
  { the dict must stay as long as its iterator, which may be the last
    thing that knows it }
  FKept := True;
  Result := R;
end;

function TManagedIterator.Exposed: TStringArray;
begin
  Result := ['__next__', 'send', 'throw', 'close'];
end;

function TManagedIterator.Value: TPickleValue;
begin
  { the pickle of an iterator is the list of what is left }
  Result := PickleList;
  Result.Items := Copy(FValue.Keys, FPos, Length(FValue.Keys));
end;

function TManagedIterator.Repr: string;
begin
  Result := '<dict_keyiterator object at 0x' +
    LowerCase(HexStr(PtrUInt(Self), 12)) + '>';
end;

function TManagedIterator.DoCall(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  if Method <> '__next__' then
    raise EPyAttributeError.Create('''dict_keyiterator'' object has no ' +
      'attribute ''' + Method + '''');
  if FSize >= 0 then
    { the same rule as in Python: the size may not change }
    if Length(FDict.Value.Keys) <> FSize then
    begin
      { stays an error from now on }
      FSize := -2;
      raise EPyRuntimeError.Create('dictionary changed size during ' +
        'iteration');
    end
    { the end; it stays there also if the dict grows }
    else if FPos = FSize then
      FSize := -1;
  if FSize = -2 then
    raise EPyRuntimeError.Create('dictionary changed size during ' +
      'iteration');
  if FSize = -1 then
    { the proxy looks for this name }
    raise EMpOtherError.CreateNamed('StopIteration', '');
  Result := FValue.Keys[FPos];
  Inc(FPos);
end;

{ ---- namespace, value and array ---- }

constructor TManagedNamespace.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FValue := PickleDict;
  { names in the call become attributes }
  FValue.Keys := Copy(Kwds.Keys);
  FValue.DictValues := Copy(Kwds.DictValues);
end;

function TManagedNamespace.Exposed: TStringArray;
begin
  Result := ['__getattribute__', '__setattr__', '__delattr__'];
end;

function TManagedNamespace.DoCall(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  I: Integer;
  K: TPickleValue;
begin
  Result := PickleNone;
  { the first argument is always the name }
  K := Arg(Args, 0);
  if K.Kind <> pkStr then
    raise EPyTypeError.Create('attribute name must be string, not ''' +
      MpTypeName(K) + '''');
  I := FindKey(FValue, K);
  if Method = '__setattr__' then
  begin
    if I < 0 then
    begin
      I := Length(FValue.Keys);
      SetLength(FValue.Keys, I + 1);
      SetLength(FValue.DictValues, I + 1);
      FValue.Keys[I] := K;
    end
    else
      FValue.DictValues := Copy(FValue.DictValues);
    FValue.DictValues[I] := Arg(Args, 1);
    Exit;
  end;
  { the two other methods need an attribute that is there }
  if I < 0 then
    raise EPyAttributeError.Create('''Namespace'' object has no attribute ' +
      '''' + K.StringValue + '''');
  if Method = '__getattribute__' then
    Exit(FValue.DictValues[I]);
  { delete it }
  FValue.Keys := Copy(FValue.Keys);
  FValue.DictValues := Copy(FValue.DictValues);
  Delete(FValue.Keys, I, 1);
  Delete(FValue.DictValues, I, 1);
end;

function TManagedNamespace.Repr: string;
var
  L: TStringList;
  V: TPickleValue;
  I: Integer;
begin
  V := Value;
  L := TStringList.Create;
  try
    for I := 0 to High(V.Keys) do
      { names with a leading underscore are private }
      if Copy(V.Keys[I].StringValue, 1, 1) <> '_' then
        L.Add(V.Keys[I].StringValue + '=' + MpRepr(V.DictValues[I]));
    { in the order of the bytes, as Python sorts }
    L.UseLocale := False;
    L.CaseSensitive := True;
    L.Sort;
    Result := '';
    for I := 0 to L.Count - 1 do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + L[I];
    end;
  finally
    L.Free;
  end;
  Result := 'Namespace(' + Result + ')';
end;

constructor TManagedValue.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FCode := Arg(Args, 0);
  FValue := Arg(Args, 1);
end;

function TManagedValue.Exposed: TStringArray;
begin
  Result := ['get', 'set'];
end;

function TManagedValue.DoCall(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  Result := PickleNone;
  if Method = 'get' then
    Result := FValue
  else
    FValue := Arg(Args, 0);
end;

function TManagedValue.Repr: string;
begin
  Result := 'Value(' + MpRepr(FCode) + ', ' + MpRepr(Value) + ')';
end;

constructor TManagedArray.Create(const Args, Kwds: TPickleValue);
var
  I: Integer;
  S: string;
begin
  S := MpText(Arg(Args, 0));
  if (Length(S) <> 1) or (Pos(S, 'bBuhHiIlLqQfd') = 0) then
    { the codes of the module array }
    raise EPyValueError.Create('bad typecode (must be b, B, u, h, H, i, ' +
      'I, l, L, q, Q, f or d)');
  { before inherited Create, which needs it }
  FCode := S[1];
  inherited Create(MpArgs([@Args.Items[1]]), Kwds);
  { each value must fit the code }
  for I := 0 to High(FValue.Items) do
    FValue.Items[I] := Stored(FValue.Items[I]);
end;

function TManagedArray.Exposed: TStringArray;
begin
  Result := ['__len__', '__getitem__', '__setitem__'];
end;

function TManagedArray.TypeText: string;
begin
  Result := 'array';
end;

{ the setitem functions of arraymodule.c }
function TManagedArray.Stored(const V: TPickleValue): TPickleValue;
var
  X: TBigNum;

  procedure Fail(const Text: string);
  begin
    raise EPyOverflowError.Create(Text);
  end;

  procedure Limit(const Low_, High_: Int64; const Name: string);
  { the texts are those of Python }
  begin
    if BigCompare(X, BigFromInt64(Low_)) < 0 then
      Fail(Name + ' is less than minimum');
    if BigCompare(X, BigFromInt64(High_)) > 0 then
      Fail(Name + ' is greater than maximum');
  end;

  { PyLong_AsLong }
  procedure FitsLong;
  begin
    if (BigCompare(X, BigFromInt64(Low(TCLong))) < 0) or
      (BigCompare(X, BigFromInt64(High(TCLong))) > 0) then
      Fail('Python int too large to convert to C long');
  end;

  { PyLong_AsUnsignedLong }
  procedure FitsUnsigned;
  begin
    if BigSign(X) < 0 then
      Fail('can''t convert negative value to unsigned int');
    if BigBitLength(X) > SizeOf(TCLong) * 8 then
      Fail('Python int too large to convert to C unsigned long');
  end;

begin
  case FCode of
    { rounded, as a real array would do it }
    'f': Exit(PickleFloat(ToSingle(MpFloat(V))));
    'd': Exit(PickleFloat(MpFloat(V)));
    'u':
      begin
        { one character, which can have several bytes }
        if (V.Kind <> pkStr) or (Length(SplitChars(V.StringValue)) <> 1)
          then
          raise EPyTypeError.Create('array item must be unicode character');
        Exit(V);
      end;
  end;
  if V.Kind = pkInt then
    X := V.IntValue
  else
    X := BigFromInt64(MpInt(V));
  case FCode of
    'b', 'B', 'h', 'H', 'i':
      { first the limit of a C long, then that of the type }
      begin
        FitsLong;
        case FCode of
          { b goes through a short in Python, which gives this text first }
          'b', 'h': Limit(-32768, 32767, 'signed short integer');
          'B': Limit(0, 255, 'unsigned byte integer');
          { these go through an int }
          'H', 'i': Limit(Low(LongInt), High(LongInt), 'signed integer');
        end;
        if FCode = 'b' then
          Limit(-128, 127, 'signed char')
        else if FCode = 'H' then
          Limit(0, 65535, 'unsigned short');
      end;
    'I':
      begin
        FitsUnsigned;
        Limit(0, High(LongWord), 'unsigned int');
      end;
    'l': FitsLong;
    'L': FitsUnsigned;
    'q':
      if (BigCompare(X, BigFromInt64(Low(Int64))) < 0) or
        (BigCompare(X, BigFromInt64(High(Int64))) > 0) then
        Fail('int too big to convert');
  { Q }
  else
    if BigSign(X) < 0 then
      Fail('can''t convert negative int to unsigned');
    if BigBitLength(X) > 64 then
      Fail('int too big to convert');
  end;
  Result := PickleBigInt(X);
end;

function TManagedArray.Repr: string;
var
  V: TPickleValue;
begin
  V := Value;
  Result := 'array(''' + FCode + '''';
  { an empty array has only its code }
  if V.Items <> nil then
    Result := Result + ', ' + MpRepr(V);
  Result := Result + ')';
end;

{ ---- queue.Queue ---- }

type
  TManagedQueue = class(TMpManaged)
  private
    FLock: TThrLock;
    FNotEmpty, FNotFull, FAllDone: TThrCondition;
    FItems: array of TPickleValue;
    FMax, FUnfinished: Int64;
    procedure Put(const V: TPickleValue; Block: Boolean; Timeout: Double);
    function Get(Block: Boolean; Timeout: Double): TPickleValue;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Value: TPickleValue; override;
    function Repr: string; override;
  end;

constructor TManagedQueue.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FMax := MpInt(Arg(Args, 0, PickleInt(0)));
  FLock := TThrLock.Create;
  { all three use the same lock }
  FNotEmpty := TThrCondition.Create(FLock);
  FNotFull := TThrCondition.Create(FLock);
  FAllDone := TThrCondition.Create(FLock);
end;

destructor TManagedQueue.Destroy;
begin
  FNotEmpty.Free;
  FNotFull.Free;
  FAllDone.Free;
  FLock.Free;
  inherited Destroy;
end;

function TManagedQueue.Exposed: TStringArray;
begin
  Result := ['empty', 'full', 'get', 'get_nowait', 'join', 'put',
    'put_nowait', 'qsize', 'task_done'];
end;

function TManagedQueue.Value: TPickleValue;
begin
  { what Python says, as a queue has locks in it }
  raise EPyTypeError.Create('cannot pickle ''_thread.lock'' object');
  Result := PickleNone;
end;

function TManagedQueue.Repr: string;
begin
  Result := '<queue.Queue object at 0x' +
    LowerCase(HexStr(PtrUInt(Self), 12)) + '>';
end;

procedure TManagedQueue.Put(const V: TPickleValue; Block: Boolean;
  Timeout: Double);
var
  EndTime, Left: Double;
begin
  { this takes the lock }
  FNotFull.Acquire;
  try
    { 0 or less means no limit }
    if FMax > 0 then
    begin
      if not Block then
      begin
        if Length(FItems) >= FMax then
          raise EMpFull.Create('');
      end
      { wait as long as it takes }
      else if IsNone(Timeout) then
        while Length(FItems) >= FMax do
          FNotFull.Wait
      else if Timeout < 0 then
        raise EPyValueError.Create('''timeout'' must be a non-negative ' +
          'number')
      else
      begin
        { other threads can be faster, so count to a fixed time }
        EndTime := MonoTime + Timeout;
        while Length(FItems) >= FMax do
        begin
          Left := EndTime - MonoTime;
          if Left <= 0 then
            raise EMpFull.Create('');
          FNotFull.Wait(Left);
        end;
      end;
    end;
    SetLength(FItems, Length(FItems) + 1);
    FItems[High(FItems)] := V;
    { for join, until task_done is called }
    Inc(FUnfinished);
    { one waiting Get can go on }
    FNotEmpty.Notify;
  finally
    FNotFull.Release;
  end;
end;

function TManagedQueue.Get(Block: Boolean; Timeout: Double): TPickleValue;
var
  EndTime, Left: Double;
begin
  FNotEmpty.Acquire;
  try
    if not Block then
    begin
      if FItems = nil then
        raise EMpEmpty.Create('');
    end
    { wait as long as it takes }
    else if IsNone(Timeout) then
      while FItems = nil do
        FNotEmpty.Wait
    else if Timeout < 0 then
      raise EPyValueError.Create('''timeout'' must be a non-negative ' +
        'number')
    else
    begin
      { other threads can be faster, so count to a fixed time }
      EndTime := MonoTime + Timeout;
      while FItems = nil do
      begin
        Left := EndTime - MonoTime;
        if Left <= 0 then
          raise EMpEmpty.Create('');
        FNotEmpty.Wait(Left);
      end;
    end;
    Result := FItems[0];
    Delete(FItems, 0, 1);
    { one waiting Put can go on }
    FNotFull.Notify;
  finally
    FNotEmpty.Release;
  end;
end;

function TManagedQueue.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  Result := PickleNone;
  case Method of
    { these take the lock themselves }
    'put': Put(Arg(Args, 0), Truth(Arg(Args, 1, PickleBool(True))),
        TimeoutArg(Args, 2));
    'put_nowait': Put(Arg(Args, 0), False, MP_NONE);
    'get': Result := Get(Truth(Arg(Args, 0, PickleBool(True))),
        TimeoutArg(Args, 1));
    'get_nowait': Result := Get(False, MP_NONE);
  else
    FLock.Acquire;
    try
      case Method of
        'qsize': Result := PickleInt(Length(FItems));
        'empty': Result := PickleBool(FItems = nil);
        'full': Result := PickleBool((FMax > 0) and
            (Length(FItems) >= FMax));
        'task_done':
          begin
            if FUnfinished <= 0 then
              raise EPyValueError.Create('task_done() called too many ' +
                'times');
            Dec(FUnfinished);
            if FUnfinished = 0 then
              { all items are done, so join can go on }
              FAllDone.NotifyAll;
          end;
        'join':
          while FUnfinished > 0 do
            { gives up the lock while it waits }
            FAllDone.Wait;
      end;
    finally
      FLock.Release;
    end;
  end;
end;

{ ---- the things of threading ---- }

type
  TManagedLock = class(TMpManaged)
  private
    FLock: TThrLock;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Repr: string; override;
  end;

  TManagedRLock = class(TMpManaged)
  private
    FLock: TThrRLock;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Repr: string; override;
  end;

  TManagedSemaphore = class(TMpManaged)
  private
    FSem: TThrSemaphore;
  protected
    procedure Make(N: Int64); virtual;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Repr: string; override;
  end;

  TManagedBounded = class(TManagedSemaphore)
  { like a semaphore, but not more releases than acquires }
  protected
    procedure Make(N: Int64); override;
  end;

  TManagedCondition = class(TMpManaged)
  private
    FCond: TThrCondition;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Repr: string; override;
  end;

  TManagedEvent = class(TMpManaged)
  private
    FEvent: TThrEvent;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Repr: string; override;
  end;

  TManagedBarrier = class(TMpManaged)
  private
    FBarrier: TThrBarrier;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Repr: string; override;
  end;

{ the arguments of acquire for a lock, where -1 is no timeout }
function LockTimeout(const Args: TPickleValue): Double;
begin
  Result := MpFloat(Arg(Args, 1, PickleInt(-1)));
end;

constructor TManagedLock.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FLock := TThrLock.Create;
end;

destructor TManagedLock.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TManagedLock.Exposed: TStringArray;
begin
  Result := ['acquire', 'release'];
end;

function TManagedLock.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  Result := PickleNone;
  if Method = 'acquire' then
    Result := PickleBool(FLock.Acquire(Truth(Arg(Args, 0,
      PickleBool(True))), LockTimeout(Args)))
  else
    FLock.Release;
end;

function TManagedLock.Repr: string;
begin
  Result := FLock.Repr;
end;

constructor TManagedRLock.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FLock := TThrRLock.Create;
end;

destructor TManagedRLock.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TManagedRLock.Exposed: TStringArray;
begin
  Result := ['acquire', 'release'];
end;

function TManagedRLock.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  Result := PickleNone;
  if Method = 'acquire' then
    Result := PickleBool(FLock.Acquire(Truth(Arg(Args, 0,
      PickleBool(True))), LockTimeout(Args)))
  else
    FLock.Release;
end;

function TManagedRLock.Repr: string;
begin
  Result := FLock.Repr;
end;

constructor TManagedSemaphore.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  Make(MpInt(Arg(Args, 0, PickleInt(1))));
end;

procedure TManagedSemaphore.Make(N: Int64);
begin
  { its methods wait here, in the server }
  FSem := TThrSemaphore.Create(N);
end;

procedure TManagedBounded.Make(N: Int64);
begin
  FSem := TThrBoundedSemaphore.Create(N);
end;

destructor TManagedSemaphore.Destroy;
begin
  FSem.Free;
  inherited Destroy;
end;

function TManagedSemaphore.Exposed: TStringArray;
begin
  Result := ['acquire', 'release'];
end;

function TManagedSemaphore.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  Result := PickleNone;
  if Method = 'acquire' then
    Result := PickleBool(FSem.Acquire(Truth(Arg(Args, 0,
      PickleBool(True))), TimeoutArg(Args, 1)))
  else
    FSem.Release(MpInt(Arg(Args, 0, PickleInt(1))));
end;

function TManagedSemaphore.Repr: string;
begin
  Result := FSem.Repr;
end;

constructor TManagedCondition.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FCond := TThrCondition.Create;
end;

destructor TManagedCondition.Destroy;
begin
  FCond.Free;
  inherited Destroy;
end;

function TManagedCondition.Exposed: TStringArray;
begin
  Result := ['acquire', 'release', 'wait', 'notify', 'notify_all'];
end;

function TManagedCondition.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  Result := PickleNone;
  case Method of
    'acquire': Result := PickleBool(FCond.Acquire(Truth(Arg(Args, 0,
        PickleBool(True))), LockTimeout(Args)));
    'release': FCond.Release;
    'wait': Result := PickleBool(FCond.Wait(TimeoutArg(Args, 0)));
    'notify': FCond.Notify(MpInt(Arg(Args, 0, PickleInt(1))));
    'notify_all': FCond.NotifyAll;
  end;
end;

function TManagedCondition.Repr: string;
begin
  Result := FCond.Repr;
end;

constructor TManagedEvent.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FEvent := TThrEvent.Create;
end;

destructor TManagedEvent.Destroy;
begin
  FEvent.Free;
  inherited Destroy;
end;

function TManagedEvent.Exposed: TStringArray;
begin
  Result := ['is_set', 'set', 'clear', 'wait'];
end;

function TManagedEvent.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  Result := PickleNone;
  case Method of
    'is_set': Result := PickleBool(FEvent.IsSet);
    'set': FEvent.SetEvent;
    'clear': FEvent.Clear;
    'wait': Result := PickleBool(FEvent.Wait(TimeoutArg(Args, 0)));
  end;
end;

function TManagedEvent.Repr: string;
begin
  Result := FEvent.Repr;
end;

constructor TManagedBarrier.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  { the action is not possible from another process }
  FBarrier := TThrBarrier.Create(MpInt(Arg(Args, 0)), nil,
    TimeoutArg(Args, 2));
end;

destructor TManagedBarrier.Destroy;
begin
  FBarrier.Free;
  inherited Destroy;
end;

function TManagedBarrier.Exposed: TStringArray;
begin
  Result := ['__getattribute__', 'wait', 'abort', 'reset'];
end;

function TManagedBarrier.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  Name: string;
begin
  Result := PickleNone;
  case Method of
    'wait': Result := PickleInt(FBarrier.Wait(TimeoutArg(Args, 0)));
    'abort': FBarrier.Abort;
    'reset': FBarrier.Reset;
  else
    { an attribute is asked by its name }
    Name := MpText(Arg(Args, 0));
    case Name of
      'parties': Result := PickleInt(FBarrier.Parties);
      'n_waiting': Result := PickleInt(FBarrier.NWaiting);
      'broken': Result := PickleBool(FBarrier.Broken);
    else
      raise EPyAttributeError.Create('''Barrier'' object has no ' +
        'attribute ''' + Name + '''');
    end;
  end;
end;

function TManagedBarrier.Repr: string;
begin
  Result := FBarrier.Repr;
end;

{ ---- the server ---- }

type
  TServerThread = class(TThrThread)
  private
    FServer: TMpServer;
    FConnection: TMpConnection;
  public
    procedure Run; override;
  end;

procedure TServerThread.Run;
begin
  try
    FServer.HandleRequest(FConnection);
  finally
    { the thread object stays until Accepter clears it }
    FreeAndNil(FConnection);
  end;
end;

constructor TMpServer.Create(const AAddress: TPickleValue;
  const AAuthkey: RawByteString);
begin
  inherited Create;
  FAuthkey := AAuthkey;
  { a queue of 128 clients that wait }
  FListener := TMpListener.Create(AAddress, '', 128);
  FLock := TThrLock.Create;
  FStop := TThrEvent.Create;
  FObjects := TStringList.Create;
  FThreads := TList.Create;
end;

{ Its threads may still run and use all of it, so the rest stays until the
  process ends. }
destructor TMpServer.Destroy;
begin
  if CurrentServer = Self then
    CurrentServer := nil;
  FListener.Close;
  { no threads, so all can go }
  if FThreads.Count = 0 then
  begin
    FListener.Free;
    FLock.Free;
    FStop.Free;
    FObjects.Free;
    FThreads.Free;
  end;
  inherited Destroy;
end;

function TMpServer.GetAddress: TPickleValue;
begin
  Result := FListener.Address;
end;

procedure TMpServer.ServeForever;
var
  T: TThrThread;
begin
  CurrentServer := Self;
  { the clients are taken in a thread, this one waits for the end }
  T := TThrThread.CreateTarget(@Accepter, '', tdTrue, 'accepter');
  FThreads.Add(T);
  T.Start;
  while not FStop.IsSet do
    { wakes up each second, as Python does }
    FStop.Wait(1);
end;

procedure TMpServer.Accepter;
var
  C: TMpConnection;
  T: TServerThread;
  I: Integer;
begin
  { one round for each client }
  while not FStop.IsSet do
  begin
    try
      C := FListener.Accept;
    except
      on E: Exception do
      begin
        { one bad client does not stop the server }
        Sleep(1);
        Continue;
      end;
    end;
    { clean up; number 0 is this thread itself }
    for I := FThreads.Count - 1 downto 1 do
      if not TThrThread(FThreads[I]).IsAlive then
      begin
        TThrThread(FThreads[I]).Free;
        FThreads.Delete(I);
      end;
    T := TServerThread.Create('', tdTrue);
    T.FServer := Self;
    T.FConnection := C;
    FThreads.Add(T);
    T.Start;
  end;
end;

{ takes the object out of the list; the caller calls Finish }
function TMpServer.Find(const Id: string): TMpManaged;
var
  I: Integer;
begin
  FLock.Acquire;
  try
    { the id is the address as a text }
    I := FObjects.IndexOf(Id);
    if I < 0 then
      raise EPyKeyError.Create(PythonReprStr(Id));
    Result := TMpManaged(FObjects.Objects[I]);
    { so nobody frees it during the call }
    Inc(Result.FBusy);
  finally
    FLock.Release;
  end;
end;

{ nobody can ask for it any more }
function IsUnused(Obj: TMpManaged): Boolean;
begin
  Result := Obj.FOwned and not Obj.FKept and (Obj.FRefs = 0) and
    (Obj.FBusy = 0);
end;

procedure TMpServer.Finish(Obj: TMpManaged);
var
  Unused: Boolean;
begin
  { other threads can do the same at this moment }
  FLock.Acquire;
  Dec(Obj.FBusy);
  Unused := IsUnused(Obj);
  FLock.Release;
  { outside of the lock, as a destructor can take its time }
  if Unused then
    Obj.Free;
end;

{ puts an object into the list; gives its id and methods }
function TMpServer.Track(Obj: TMpManaged; const TypeId: string):
  TPickleValue;
var
  Id: string;
  Names: TPickleValue;
  L: TStringArray;
  I: Integer;
begin
  Id := LowerCase(HexStr(PtrUInt(Obj), 12));
  { without the zeros in front, as Python writes it }
  while (Length(Id) > 1) and (Id[1] = '0') do
    Delete(Id, 1, 1);
  Debug(PythonReprStr(TypeId) + ' callable returned object with id ' +
    PythonReprStr(Id));
  FLock.Acquire;
  try
    I := FObjects.IndexOf(Id);
    if I < 0 then
      FObjects.AddObject(Id, Obj);
    { for the proxy that will be made }
    Inc(Obj.FRefs);
  finally
    FLock.Release;
  end;
  Names := PickleTuple;
  L := Obj.Exposed;
  for I := 0 to High(L) do
    PickleListAppend(Names, PickleStr(L[I]));
  Result := MpArgs([Id, @Names]);
end;

function TMpServer.CreateObject(const TypeId: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  I: Integer;
  Obj: TMpManaged;
begin
  I := FindManaged(TypeId);
  if I < 0 then
    raise EPyKeyError.Create(PythonReprStr(TypeId));
  { a function makes it, and it belongs to that function }
  if Assigned(ManagedTypes[I].Factory) then
    Obj := ManagedTypes[I].Factory(Args)
  else if ManagedTypes[I].Cls <> nil then
  begin
    Obj := ManagedTypes[I].Cls.Create(Args, Kwds);
    { made here, so the server frees it }
    Obj.FOwned := True;
  end
  else
    raise EPyValueError.Create('Without callable, must have one ' +
      'non-keyword argument');
  Result := Track(Obj, TypeId);
end;

procedure TMpServer.IncRef(const Id: string);
var
  Obj: TMpManaged;
begin
  { Find has marked it as busy }
  Obj := Find(Id);
  FLock.Acquire;
  Inc(Obj.FRefs);
  Dec(Obj.FBusy);
  FLock.Release;
end;

procedure TMpServer.DecRef(const Id: string);
var
  Obj: TMpManaged;
begin
  Obj := Find(Id);
  FLock.Acquire;
  try
    { no proxy counts it }
    if Obj.FRefs <= 0 then
    begin
      if Obj.FKept then
      begin
        Debug('Server DECREF skipping ' + PythonReprStr(Id));
        Exit;
      end;
      raise EPyAssertionError.Create(Format('Id %s (%s) has refcount %d, ' +
        'not 1+', [Id, Obj.Repr, Obj.FRefs]));
    end;
    Dec(Obj.FRefs);
    { an object that is in another one can still be asked for }
    if (Obj.FRefs = 0) and not Obj.FKept then
    begin
      Debug('disposing of obj with id ' + PythonReprStr(Id));
      { the memory itself goes in Finish }
      FObjects.Delete(FObjects.IndexOf(Id));
    end;
  finally
    FLock.Release;
    Finish(Obj);
  end;
end;

function TMpServer.DebugInfo: string;
var
  L: TStringList;
  I: Integer;
  Obj: TMpManaged;
begin
  L := TStringList.Create;
  try
    FLock.Acquire;
    try
      for I := 0 to FObjects.Count - 1 do
      begin
        Obj := TMpManaged(FObjects.Objects[I]);
        { only those that a proxy knows }
        if Obj.FRefs > 0 then
          { at most 75 characters of the text }
          L.Add(Format('  %s:       refcount=%d'#10'    %s', [FObjects[I],
            Obj.FRefs, Copy(Obj.Repr, 1, 75)]));
      end;
    finally
      FLock.Release;
    end;
    L.Sort;
    Result := '';
    for I := 0 to L.Count - 1 do
    begin
      if I > 0 then
        Result := Result + #10;
      Result := Result + L[I];
    end;
  finally
    L.Free;
  end;
end;

function TMpServer.PublicCall(C: TMpConnection; const Name: string;
  const Args, Kwds: TPickleValue): TPickleValue;
var
  Rest: TPickleValue;
  I, N: Integer;
begin
  { the names of the requests are those of Python }
  Result := PickleNone;
  case Name of
    'dummy': ;
    'create':
      begin
        { the first argument is the type, the rest is for the object }
        Rest := PickleTuple;
        Rest.Items := Copy(Args.Items, 1, Length(Args.Items));
        Result := CreateObject(MpText(Arg(Args, 0)), Rest, Kwds);
      end;
    'incref': IncRef(MpText(Arg(Args, 0)));
    'decref': DecRef(MpText(Arg(Args, 0)));
    'debug_info': Result := PickleStr(DebugInfo);
    'number_of_objects':
      begin
        N := 0;
        FLock.Acquire;
        for I := 0 to FObjects.Count - 1 do
          { one for each that is in use }
          Inc(N, Ord(TMpManaged(FObjects.Objects[I]).FRefs > 0));
        FLock.Release;
        Result := PickleInt(N);
      end;
    'accept_connection':
      begin
        { the client gives its thread a name }
        ThreadingCurrentThread.Name := MpText(Arg(Args, 0));
        C.Send(MpArgs(['#RETURN', nil]));
        { stays here until the client goes }
        ServeClient(C);
      end;
    'shutdown':
      begin
        Debug('manager received shutdown message');
        try
          { the answer first, then the end }
          C.Send(MpArgs(['#RETURN', nil]));
        finally
          FStop.SetEvent;
        end;
      end;
  else
    raise EPyAssertionError.Create(PythonReprStr(Name) + ' unrecognized');
  end;
end;

procedure TMpServer.HandleRequest(C: TMpConnection);
var
  Request, Reply: TPickleValue;
begin
  try
    { both sides must know the key }
    MpDeliverChallenge(C, FAuthkey);
    MpAnswerChallenge(C, FAuthkey);
    C.FSerializer := FSerializer;
    Request := C.Recv;
    Reply := PublicCall(C, MpText(Request.Items[1]), Request.Items[2],
      { the first item is not used }
      Request.Items[3]);
    Reply := MpArgs(['#RETURN', @Reply]);
  except
    { the client gets the error, the server goes on }
    on E: Exception do
      Reply := MpArgs(['#TRACEBACK', TracebackText(E)]);
  end;
  try
    { a connection that was served is at its end }
    if not C.Closed then
      C.Send(Reply);
  except
    on E: Exception do
      { the client is gone }
      Info('Failure to send message: ' + MpRepr(Reply));
  end;
end;

{ the answer to a call of a method }
function TMpServer.Answer(const Request: TPickleValue): TPickleValue;
var
  Obj, New: TMpManaged;
  Method, TypeId: string;
  V: TPickleValue;

  function IsExposed: Boolean;
  var
    L: TStringArray;
    I: Integer;
  begin
    { only the methods in the list can be called }
    L := Obj.Exposed;
    for I := 0 to High(L) do
      if L[I] = Method then
        Exit(True);
    Result := False;
  end;

begin
  Method := MpText(Request.Items[1]);
  Obj := Find(MpText(Request.Items[0]));
  try
    if IsExposed then
    begin
      try
        { a method that makes a new object in the server }
        New := Obj.CallNew(Method, Request.Items[2], Request.Items[3],
          TypeId);
        if New <> nil then
        begin
          New.FOwned := True;
          V := Track(New, TypeId);
          { the client builds a proxy from this }
          Exit(MpArgs(['#PROXY', @V.Items[1], TypeId, @V.Items[0]]));
        end;
        V := Obj.Call(Method, Request.Items[2], Request.Items[3]);
      except
        on E: Exception do
        begin
          V := ExcToValue(E);
          { an error of the method, raised again in the client }
          Exit(MpArgs(['#ERROR', @V]));
        end;
      end;
    end
    else if (Method = '__str__') or (Method = '__repr__') then
      { these work for each object }
      V := PickleStr(Obj.Repr)
    else if Method = '#GETVALUE' then
      try
        { a copy of the whole value }
        V := Obj.Value;
      except
        on E: Exception do
          { this value cannot travel }
          Exit(MpArgs(['#UNSERIALIZABLE', TracebackText(E)]));
      end
    else
      raise EPyKeyError.Create(PythonReprStr(Method));
    Result := MpArgs(['#RETURN', @V]);
  finally
    Finish(Obj);
  end;
end;

procedure TMpServer.ServeClient(C: TMpConnection);
var
  Request, Reply: TPickleValue;
begin
  Debug('starting server thread to service ' +
    PythonReprStr(ThreadingCurrentThread.Name));
  { one request after the other }
  while not FStop.IsSet do
  begin
    try
      Request := C.Recv;
      Reply := Answer(Request);
    except
      on E: Exception do
      begin
        { the client is gone, which is normal }
        if (E is EPyEOFError) or (E is EPyConnectionResetError) then
        begin
          Debug('got EOF -- exiting thread serving ' +
            PythonReprStr(ThreadingCurrentThread.Name));
          Break;
        end;
        { a request that makes no sense }
        Reply := MpArgs(['#TRACEBACK', TracebackText(E)]);
      end;
    end;
    try
      try
        C.Send(Reply);
      except
        on E: Exception do
        begin
          { the connection is broken, so nothing can be sent }
          if E is EPyOSError then
            raise;
          { the value could not be pickled }
          C.Send(MpArgs(['#UNSERIALIZABLE', TracebackText(E)]));
        end;
      end;
    except
      on E: Exception do
      begin
        Info('exception in thread serving ' +
          PythonReprStr(ThreadingCurrentThread.Name));
        Break;
      end;
    end;
  end;
  C.Close;
end;

{ ---- the proxies of a thread ---- }

procedure TMpManagerState.AddRef;
begin
  InterlockedIncrement(FRefs);
end;

procedure TMpManagerState.DropRef;
begin
  { the last one frees it }
  if InterlockedDecrement(FRefs) = 0 then
    Free;
end;

{ the caller has BaseLock }
function StateOf(const Address: TPickleValue): TLocalState;
var
  I: Integer;
begin
  { one entry for each server }
  for I := 0 to High(LocalStates) do
    if MpEqual(LocalStates[I].Address, Address) then
      Exit(LocalStates[I]);
  Result := TLocalState.Create;
  Result.Address := Address;
  SetLength(LocalStates, Length(LocalStates) + 1);
  LocalStates[High(LocalStates)] := Result;
end;

{ forgets the connections and proxies to an address; all for None }
procedure DropStates(const Address: TPickleValue);
var
  I, J: Integer;
begin
  EnterCriticalSection(BaseLock);
  { from the end, as entries are removed }
  for I := High(LocalStates) downto 0 do
    if (Address.Kind = pkNone) or MpEqual(LocalStates[I].Address, Address)
      then
    begin
      for J := 0 to High(LocalStates[I].Connections) do
        LocalStates[I].Connections[J].Connection.Free;
      LocalStates[I].Free;
      Delete(LocalStates, I, 1);
    end;
  LeaveCriticalSection(BaseLock);
end;

function FindConnection(S: TLocalState): Integer;
begin
  for Result := 0 to High(S.Connections) do
    { each thread has its own connection }
    if S.Connections[Result].Thread = ThreadingGetIdent then
      Exit;
  Result := -1;
end;

function TMpProxy.GetConnection: TMpConnection;
var
  S: TLocalState;
  I: Integer;
begin
  Result := nil;
  { other threads use the same lists }
  EnterCriticalSection(BaseLock);
  S := StateOf(FAddress);
  I := FindConnection(S);
  if I >= 0 then
    Result := S.Connections[I].Connection;
  LeaveCriticalSection(BaseLock);
end;

{ closes the connections of threads that have ended }
procedure PurgeConnections(S: TLocalState);
var
  T: TThrThreadArray;
  I, J: Integer;
begin
  { all threads that live now }
  T := ThreadingEnumerate;
  for I := High(S.Connections) downto 0 do
  begin
    J := 0;
    while (J < Length(T)) and (T[J].Ident <> S.Connections[I].Thread) do
      Inc(J);
    { the thread is not there any more }
    if J = Length(T) then
    begin
      S.Connections[I].Connection.Free;
      Delete(S.Connections, I, 1);
    end;
  end;
end;

procedure TMpProxy.Connect;
var
  C: TMpConnection;
  S: TLocalState;
  Name: string;
  T: TThreadConnection;
begin
  Debug('making connection to manager');
  Name := MpCurrentProcess.Name;
  { the main thread is not named }
  if ThreadingCurrentThread.Name <> 'MainThread' then
    Name := Name + '|' + ThreadingCurrentThread.Name;
  C := ManagerClient(FAddress, FAuthkey, FSerializer);
  try
    { from now on the connection serves only this thread }
    DispatchCall(C, 'accept_connection', MpArgs([Name]), PickleDict);
  except
    C.Free;
    raise;
  end;
  T.Thread := ThreadingGetIdent;
  T.Connection := C;
  EnterCriticalSection(BaseLock);
  S := StateOf(FAddress);
  { a good moment to clean up }
  PurgeConnections(S);
  SetLength(S.Connections, Length(S.Connections) + 1);
  S.Connections[High(S.Connections)] := T;
  LeaveCriticalSection(BaseLock);
end;

procedure TMpProxy.Init(const ATypeId, AId: string;
  const AAddress: TPickleValue; const AAuthkey: RawByteString;
  const ASerializer: string; AState: TMpManagerState; AIncRef: Boolean);
begin
  FTypeId := ATypeId;
  FId := AId;
  FAddress := AAddress;
  FAuthkey := AAuthkey;
  FSerializer := ASerializer;
  FState := AState;
  { the state lives as long as a proxy needs it }
  if FState <> nil then
    FState.AddRef;
  { a number for this proxy in this process }
  FSerial := InterlockedIncrement64(NextSerial) - 1;
  if AIncRef then
    IncRef;
  {$IFDEF UNIX}
  { a forked child has a copy that must be counted too }
  WatchForks;
  {$ENDIF}
end;

procedure TMpProxy.IncRef;
var
  S: TLocalState;
begin
  { the server counts one more }
  AskServer(FAddress, FAuthkey, FSerializer, 'incref', MpArgs([FId]), PickleDict);
  Debug('INCREF ' + PythonReprStr(FId));
  EnterCriticalSection(BaseLock);
  S := StateOf(FAddress);
  SetLength(S.Serials, Length(S.Serials) + 1);
  S.Serials[High(S.Serials)] := FSerial;
  LeaveCriticalSection(BaseLock);
  { high, so it runs before the manager ends }
  FFinal := TFinalizer.Create(@DecRef, 10);
end;

procedure TMpProxy.DecRef;
var
  S: TLocalState;
  I: Integer;
  C: TMpConnection;
begin
  EnterCriticalSection(BaseLock);
  S := StateOf(FAddress);
  { it does not count here any more }
  for I := High(S.Serials) downto 0 do
    if S.Serials[I] = FSerial then
      Delete(S.Serials, I, 1);
  LeaveCriticalSection(BaseLock);
  { after the end of the server there is nothing to tell }
  if (FState = nil) or (FState.FValue = msStarted) then
    try
      Debug('DECREF ' + PythonReprStr(FId));
      AskServer(FAddress, FAuthkey, FSerializer, 'decref', MpArgs([FId]), PickleDict);
    except
      { too late for an error; the server may be gone }
      on E: Exception do
        Debug('... decref failed ' + E.Message);
    end
  else
    Debug('DECREF ' + PythonReprStr(FId) +
      ' -- manager already shutdown');
  C := nil;
  EnterCriticalSection(BaseLock);
  S := StateOf(FAddress);
  { the last one of this process for that server }
  if S.Serials = nil then
  begin
    I := FindConnection(S);
    if I >= 0 then
    begin
      C := S.Connections[I].Connection;
      Delete(S.Connections, I, 1);
    end;
  end;
  LeaveCriticalSection(BaseLock);
  if C <> nil then
  begin
    Debug('thread ' + PythonReprStr(ThreadingCurrentThread.Name) +
      ' has no more proxies so closing conn');
    { outside of the lock }
    C.Free;
  end;
end;

procedure TMpProxy.AfterFork;
begin
  { these belong to the parent }
  FState := nil;
  FFinal := nil;
  { this one was never counted }
  if FCounted then
    Exit;
  try
    IncRef;
  except
    on E: Exception do
      Info('incref failed: ' + E.Message);
  end;
end;

destructor TMpProxy.Destroy;
begin
  if FFinal <> nil then
    { calls DecRef }
    TFinalizer(FFinal).Call;
  if FState <> nil then
    FState.DropRef;
  inherited Destroy;
end;

function TMpProxy.GetState: TPickleValue;
var
  Key: TPickleValue;
begin
  Key := PickleNone;
  { the key may only go to a new process }
  if SpawningPopen <> nil then
    Key := MpBytes(FAuthkey);
  Result := MpArgs([FTypeId, FId, @FAddress, @Key, FSerializer]);
end;

{ RebuildProxy }
procedure TMpProxy.SetState(const State: TPickleValue);
var
  Key: RawByteString;
  Obj: TMpManaged;
  Id_: string;
begin
  { the key of this process, if none was sent }
  Key := MpCurrentProcess.Authkey;
  if State.Items[3].Kind <> pkNone then
    Key := MpText(State.Items[3]);
  Id_ := MpText(State.Items[1]);
  { we are inside of the server itself }
  if (CurrentServer <> nil) and MpEqual(CurrentServer.Address,
    State.Items[2]) then
  begin
    Debug('Rebuild a proxy owned by manager');
    Obj := CurrentServer.Find(Id_);
    { it is in another object now, so it must stay }
    Obj.FKept := True;
    CurrentServer.Finish(Obj);
    { no counting, as this would be a call to ourselves }
    FCounted := True;
    Init(MpText(State.Items[0]), Id_, State.Items[2], Key,
      State.Items[4].StringValue, nil, False);
  end
  else
    { the parent keeps its proxy as long as this process gets its
      arguments }
    Init(MpText(State.Items[0]), Id_, State.Items[2], Key,
      State.Items[4].StringValue, nil, not Inheriting);
end;

function TMpProxy.CallMethod(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
var
  C: TMpConnection;
  Reply: TPickleValue;
  Proxy: TMpProxy;
begin
  { each thread uses its own connection }
  C := GetConnection;
  if C = nil then
  begin
    Debug('thread ' + PythonReprStr(ThreadingCurrentThread.Name) +
      ' does not own a connection');
    Connect;
    C := GetConnection;
  end;
  { the id tells the server which object is meant }
  C.Send(MpArgs([FId, Method, @Args, @Kwds]));
  Reply := C.Recv;
  if IsReturn(Reply) then
    Exit(Reply.Items[1]);
  { only this answer is not an error }
  if MpText(Reply.Items[0]) <> '#PROXY' then
    raise AnswerError(Reply);
  { the method gave a new object, so make a proxy for it }
  Proxy := TMpProxy(ProxyClassOf(MpText(Reply.Items[2])).CreateBare);
  Proxy.Init(MpText(Reply.Items[2]), MpText(Reply.Items[3]), FAddress,
    FAuthkey, FSerializer, FState, True);
  { the server had counted one for the way to here }
  AskServer(FAddress, FAuthkey, FSerializer, 'decref', MpArgs([Proxy.FId]),
    PickleDict);
  Result := MpRef(Proxy);
end;

function TMpProxy.Call(const Method: string; const Args: array of const):
  TPickleValue;
begin
  Result := CallMethod(Method, MpArgs(Args), PickleDict);
end;

function TMpProxy.GetValue: TPickleValue;
begin
  Result := Call('#GETVALUE', []);
end;

function TMpProxy.PyType: string;
begin
  Result := 'AutoProxy[' + FTypeId + ']';
end;

function TMpProxy.Repr: string;
begin
  Result := Format('<%s object, typeid %s at 0x%s>', [PyType,
    PythonReprStr(FTypeId), LowerCase(HexStr(PtrUInt(Self), 12))]);
end;

function TMpProxy.Str: string;
begin
  try
    Result := MpText(Call('__repr__', []));
  except
    on Exception do
    begin
      Result := Repr;
      { the text of Repr without its last sign }
      Result := Copy(Result, 1, Length(Result) - 1) +
        '; ''__str__()'' failed>';
    end;
  end;
end;

{ ---- the proxies of the types ---- }

{ None for MP_NONE and MP_DEFAULT }
function NoneOr(T: Double): TPickleValue;
begin
  Result := PickleNone;
  { MP_NONE has no value to send }
  if not IsNone(T) then
    Result := PickleFloat(T);
end;

function NoneOrInt(I: Int64): TPickleValue;
begin
  Result := PickleNone;
  if I <> MP_DEFAULT then
    Result := PickleInt(I);
end;

function SliceArg(Start, Stop, Step: Int64): TPickleValue;
var
  A, B: TPickleValue;
begin
  A := NoneOrInt(Start);
  B := NoneOrInt(Stop);
  { a slice travels as a tuple of three }
  Result := MpArgs([@A, @B, Step]);
end;

function TMpIteratorProxy.PyType: string;
begin
  Result := 'IteratorProxy';
end;

function TMpIteratorProxy.Next(out V: TPickleValue): Boolean;
begin
  V := PickleNone;
  Result := True;
  try
    V := Call('__next__', []);
  except
    on E: EMpOtherError do
      { the end is told by an exception }
      if E.PyName = 'StopIteration' then
        Result := False
      else
        raise;
  end;
end;

function TMpListProxy.PyType: string;
begin
  Result := 'ListProxy';
end;

function TMpListProxy.GetItem(I: Int64): TPickleValue;
begin
  Result := Call('__getitem__', [I]);
end;

procedure TMpListProxy.SetItem(I: Int64; const V: TPickleValue);
begin
  Call('__setitem__', [I, @V]);
end;

function TMpListProxy.Len: Int64;
begin
  Result := MpInt(Call('__len__', []));
end;

function TMpListProxy.Contains(const V: TPickleValue): Boolean;
begin
  Result := Call('__contains__', [@V]).BoolValue;
end;

function TMpListProxy.Add(const V: TPickleValue): TPickleValue;
begin
  Result := Call('__add__', [@V]);
end;

function TMpListProxy.Mul(N: Int64): TPickleValue;
begin
  Result := Call('__mul__', [N]);
end;

function TMpListProxy.Reversed: TPickleValue;
begin
  Result := Call('__reversed__', []);
end;

procedure TMpListProxy.IMul(N: Int64);
begin
  Call('__imul__', [N]);
end;

procedure TMpListProxy.Append(const V: TPickleValue);
begin
  Call('append', [@V]);
end;

procedure TMpListProxy.Extend(const V: TPickleValue);
begin
  Call('extend', [@V]);
end;

procedure TMpListProxy.Insert(I: Int64; const V: TPickleValue);
begin
  Call('insert', [I, @V]);
end;

function TMpListProxy.Pop(I: Int64): TPickleValue;
begin
  Result := Call('pop', [I]);
end;

procedure TMpListProxy.Remove(const V: TPickleValue);
begin
  Call('remove', [@V]);
end;

function TMpListProxy.IndexOf(const V: TPickleValue): Int64;
begin
  Result := MpInt(Call('index', [@V]));
end;

function TMpListProxy.CountOf(const V: TPickleValue): Int64;
begin
  Result := MpInt(Call('count', [@V]));
end;

procedure TMpListProxy.Reverse;
begin
  Call('reverse', []);
end;

procedure TMpListProxy.Sort(Descending: Boolean);
var
  Kwds: TPickleValue;
begin
  Kwds := PickleDict;
  if Descending then
    { only sent when it is needed }
    PickleDictSet(Kwds, PickleStr('reverse'), PickleBool(True));
  CallMethod('sort', PickleTuple, Kwds);
end;

procedure TMpListProxy.Delete(I: Int64);
begin
  Call('__delitem__', [I]);
end;

function TMpListProxy.Slice(Start, Stop, Step: Int64): TPickleValue;
var
  S: TPickleValue;
begin
  S := SliceArg(Start, Stop, Step);
  Result := Call('__getitem__', [@S]);
end;

procedure TMpListProxy.SetSlice(Start, Stop, Step: Int64;
  const V: TPickleValue);
var
  S: TPickleValue;
begin
  S := SliceArg(Start, Stop, Step);
  Call('__setitem__', [@S, @V]);
end;

procedure TMpListProxy.DeleteSlice(Start, Stop, Step: Int64);
var
  S: TPickleValue;
begin
  S := SliceArg(Start, Stop, Step);
  Call('__delitem__', [@S]);
end;

function TMpDictProxy.PyType: string;
begin
  Result := 'DictProxy';
end;

function TMpDictProxy.GetItem(const Key: TPickleValue): TPickleValue;
begin
  Result := Call('__getitem__', [@Key]);
end;

procedure TMpDictProxy.SetItem(const Key, V: TPickleValue);
begin
  Call('__setitem__', [@Key, @V]);
end;

function TMpDictProxy.GetNamed(const Key: string): TPickleValue;
begin
  Result := Call('__getitem__', [Key]);
end;

procedure TMpDictProxy.SetNamed(const Key: string; const V: TPickleValue);
begin
  Call('__setitem__', [Key, @V]);
end;

function TMpDictProxy.Len: Int64;
begin
  Result := MpInt(Call('__len__', []));
end;

function TMpDictProxy.Contains(const Key: TPickleValue): Boolean;
begin
  Result := Call('__contains__', [@Key]).BoolValue;
end;

procedure TMpDictProxy.Delete(const Key: TPickleValue);
begin
  Call('__delitem__', [@Key]);
end;

function TMpDictProxy.Get(const Key: TPickleValue): TPickleValue;
begin
  Result := Call('get', [@Key]);
end;

function TMpDictProxy.Get(const Key, Default_: TPickleValue):
  TPickleValue;
begin
  Result := Call('get', [@Key, @Default_]);
end;

function TMpDictProxy.Pop(const Key: TPickleValue): TPickleValue;
begin
  Result := Call('pop', [@Key]);
end;

function TMpDictProxy.Pop(const Key, Default_: TPickleValue):
  TPickleValue;
begin
  Result := Call('pop', [@Key, @Default_]);
end;

function TMpDictProxy.PopItem: TPickleValue;
begin
  Result := Call('popitem', []);
end;

function TMpDictProxy.SetDefault(const Key, Default_: TPickleValue):
  TPickleValue;
begin
  Result := Call('setdefault', [@Key, @Default_]);
end;

procedure TMpDictProxy.Update(const V: TPickleValue);
begin
  Call('update', [@V]);
end;

procedure TMpDictProxy.Clear;
begin
  Call('clear', []);
end;

function TMpDictProxy.Copy: TPickleValue;
begin
  Result := Call('copy', []);
end;

function TMpDictProxy.Keys: TPickleValue;
begin
  Result := Call('keys', []);
end;

function TMpDictProxy.Values: TPickleValue;
begin
  Result := Call('values', []);
end;

function TMpDictProxy.Pairs: TPickleValue;
begin
  Result := Call('items', []);
end;

function TMpDictProxy.Iterate: TMpIteratorProxy;
begin
  { the answer is a proxy, which belongs to the caller }
  Result := TMpIteratorProxy(MpObj(Call('__iter__', [])));
end;

function TMpNamespaceProxy.PyType: string;
begin
  Result := 'NamespaceProxy';
end;

function TMpNamespaceProxy.GetAttr(const Name: string): TPickleValue;
begin
  Result := Call('__getattribute__', [Name]);
end;

procedure TMpNamespaceProxy.SetAttr(const Name: string;
  const V: TPickleValue);
begin
  Call('__setattr__', [Name, @V]);
end;

procedure TMpNamespaceProxy.DelAttr(const Name: string);
begin
  Call('__delattr__', [Name]);
end;

function TMpValueProxy.PyType: string;
begin
  Result := 'ValueProxy';
end;

function TMpValueProxy.Read: TPickleValue;
begin
  Result := Call('get', []);
end;

procedure TMpValueProxy.Write(const V: TPickleValue);
begin
  Call('set', [@V]);
end;

function TMpArrayProxy.PyType: string;
begin
  Result := 'ArrayProxy';
end;

function TMpArrayProxy.GetItem(I: Int64): TPickleValue;
begin
  Result := Call('__getitem__', [I]);
end;

procedure TMpArrayProxy.SetItem(I: Int64; const V: TPickleValue);
begin
  Call('__setitem__', [I, @V]);
end;

function TMpArrayProxy.Len: Int64;
begin
  Result := MpInt(Call('__len__', []));
end;

function TMpArrayProxy.Slice(Start, Stop, Step: Int64): TPickleValue;
var
  S: TPickleValue;
begin
  S := SliceArg(Start, Stop, Step);
  Result := Call('__getitem__', [@S]);
end;

procedure TMpQueueProxy.Put(const V: TPickleValue; Block: Boolean;
  Timeout: Double);
var
  T: TPickleValue;
begin
  T := NoneOr(Timeout);
  Call('put', [@V, Block, @T]);
end;

procedure TMpQueueProxy.PutNowait(const V: TPickleValue);
begin
  Call('put_nowait', [@V]);
end;

function TMpQueueProxy.Get(Block: Boolean; Timeout: Double):
  TPickleValue;
var
  T: TPickleValue;
begin
  T := NoneOr(Timeout);
  Result := Call('get', [Block, @T]);
end;

function TMpQueueProxy.GetNowait: TPickleValue;
begin
  Result := Call('get_nowait', []);
end;

function TMpQueueProxy.QSize: Int64;
begin
  Result := MpInt(Call('qsize', []));
end;

function TMpQueueProxy.Empty: Boolean;
begin
  Result := Call('empty', []).BoolValue;
end;

function TMpQueueProxy.Full: Boolean;
begin
  Result := Call('full', []).BoolValue;
end;

procedure TMpQueueProxy.TaskDone;
begin
  Call('task_done', []);
end;

procedure TMpQueueProxy.Join;
begin
  Call('join', []);
end;

function TMpAcquirerProxy.PyType: string;
begin
  Result := 'AcquirerProxy';
end;

function TMpAcquirerProxy.Acquire(Block: Boolean; Timeout: Double):
  Boolean;
begin
  if IsNone(Timeout) then
    { without a timeout only one argument is sent }
    Result := Call('acquire', [Block]).BoolValue
  else
    Result := Call('acquire', [Block, Timeout]).BoolValue;
end;

procedure TMpAcquirerProxy.Release;
begin
  Call('release', []);
end;

function TMpConditionProxy.PyType: string;
begin
  Result := 'ConditionProxy';
end;

function TMpConditionProxy.Wait(Timeout: Double): Boolean;
var
  T: TPickleValue;
begin
  T := NoneOr(Timeout);
  Result := Call('wait', [@T]).BoolValue;
end;

procedure TMpConditionProxy.Notify(N: Integer);
begin
  Call('notify', [N]);
end;

procedure TMpConditionProxy.NotifyAll;
begin
  Call('notify_all', []);
end;

function TMpConditionProxy.WaitFor(Predicate: TMpNestedPredicate;
  Timeout: Double): Boolean;
var
  EndTime, Left: Double;
begin
  { the condition may be true already }
  Result := Predicate();
  Left := MP_NONE;
  EndTime := 0;
  if not IsNone(Timeout) then
    EndTime := MonoTime + Timeout;
  while not Result do
  begin
    if not IsNone(Timeout) then
    { only the time that is left }
    begin
      Left := EndTime - MonoTime;
      if Left <= 0 then
        Break;
    end;
    Wait(Left);
    { each wait can end without a reason }
    Result := Predicate();
  end;
end;

function TMpEventProxy.PyType: string;
begin
  Result := 'EventProxy';
end;

function TMpEventProxy.IsSet: Boolean;
begin
  Result := Call('is_set', []).BoolValue;
end;

procedure TMpEventProxy.SetEvent;
begin
  Call('set', []);
end;

procedure TMpEventProxy.Clear;
begin
  Call('clear', []);
end;

function TMpEventProxy.Wait(Timeout: Double): Boolean;
var
  T: TPickleValue;
begin
  T := NoneOr(Timeout);
  Result := Call('wait', [@T]).BoolValue;
end;

function TMpBarrierProxy.PyType: string;
begin
  Result := 'BarrierProxy';
end;

function TMpBarrierProxy.Wait(Timeout: Double): Int64;
var
  T: TPickleValue;
begin
  T := NoneOr(Timeout);
  Result := MpInt(Call('wait', [@T]));
end;

procedure TMpBarrierProxy.Reset;
begin
  Call('reset', []);
end;

procedure TMpBarrierProxy.Abort;
begin
  Call('abort', []);
end;

function TMpBarrierProxy.GetParties: Int64;
begin
  Result := MpInt(Call('__getattribute__', ['parties']));
end;

function TMpBarrierProxy.GetWaiting: Int64;
begin
  Result := MpInt(Call('__getattribute__', ['n_waiting']));
end;

function TMpBarrierProxy.GetBroken: Boolean;
begin
  Result := Call('__getattribute__', ['broken']).BoolValue;
end;

{ ---- the manager ---- }

{ the arguments: address, authkey, writer, initializer, its arguments,
  whether the memory is that of the parent, the serializer and whether it
  is the server for shared memory }
procedure RunServer(const Args: TPickleValue);
var
  Init: TMpCallable;
  Kind: TMpServerClass;
  Server: TMpServer;
  Writer: TMpConnection;
begin
  {$IFDEF UNIX}
  { ctrl-C is for the parent, which then ends this process }
  fpSignal(SIGINT, SignalHandler(SIG_IGN));
  {$ELSE}
  SetConsoleCtrlHandler(nil, True);
  {$ENDIF}
  { what the caller wants to run first in the new process }
  Init := RefToFunction(Args.Items[3], Args.Items[5].BoolValue);
  if IsCallable(Init) then
    CallIt(Init, Args.Items[4], PickleDict);
  Kind := TMpServer;
  if Args.Items[7].BoolValue then
    Kind := TMpSharedMemoryServer;
  Server := Kind.Create(Args.Items[0], MpText(Args.Items[1]));
  Server.FSerializer := Args.Items[6].StringValue;
  Writer := TMpConnection(MpObj(Args.Items[2]));
  { now the parent knows the address }
  Writer.Send(Server.Address);
  Writer.Close;
  Info('manager serving at ' + MpRepr(Server.Address));
  { returns after a shutdown }
  Server.ServeForever;
end;

constructor TMpManager.Create(const AAddress: TPickleValue;
  const AAuthkey: RawByteString; ACtx: TMpContext;
  ShutdownTimeout: Double; const ASerializer: string);
begin
  inherited Create;
  { '' stands for pickles here }
  if ASerializer <> 'pickle' then
    FSerializer := SerializerOf(ASerializer).Name;
  FAddress := AAddress;
  FAuthkey := AAuthkey;
  { without a key take that of the process }
  if FAuthkey = '' then
    FAuthkey := MpCurrentProcess.Authkey;
  FCtx := ACtx;
  if FCtx = nil then
    FCtx := DefaultContext;
  FTimeout := ShutdownTimeout;
  FState := TMpManagerState.Create;
  { a proxy can live longer than the manager }
  FState.AddRef;
end;

constructor TMpManager.Create;
begin
  Create(PickleNone);
end;

destructor TMpManager.Destroy;
begin
  Shutdown;
  FProcess.Free;
  if FState <> nil then
    FState.DropRef;
  inherited Destroy;
end;

function TMpManager.Repr: string;
begin
  Result := '<multiprocessing.managers.' + PyType + ' object at 0x' +
    LowerCase(HexStr(PtrUInt(Self), 12)) + '>';
end;

function TMpManager.PyType: string;
begin
  Result := 'SyncManager';
end;

function TMpManager.ServerClass: TMpServerClass;
begin
  Result := TMpServer;
end;

function TMpManager.HasType(const TypeId: string): Boolean;
begin
  { the server knows better }
  Result := TypeId <> '';
end;

procedure TMpManager.NeedInitial(ForServer: Boolean);
begin
  { start only once; a descendant has other words for a server }
  if ForServer and (FState = nil) then
    Exit;
  if FState.FValue = msStarted then
    raise EMpProcessError.Create('Already started server');
  if FState.FValue = msShutdown then
    raise EMpProcessError.Create('Manager has shut down');
end;

function TMpManager.GetServer: TMpServer;
begin
  NeedInitial(True);
  Result := ServerClass.Create(FAddress, FAuthkey);
  Result.FSerializer := FSerializer;
end;

procedure TMpManager.Connect;
begin
  { only to see that it is there and knows the key }
  AskServer(FAddress, FAuthkey, FSerializer, 'dummy', PickleTuple, PickleDict);
  FState.FValue := msStarted;
end;

procedure TMpManager.Start(Initializer: TMpProc);
begin
  Start(Initializer, []);
end;

procedure TMpManager.Start(Initializer: TMpProc;
  const InitArgs: array of const);
var
  R, W: TMpConnection;
  Key, Init, Args: TPickleValue;
  Fork: Boolean;
begin
  NeedInitial(False);
  Fork := FCtx.StartMethod = 'fork';
  { to learn the address from the new process }
  MpPipe(R, W, False);
  try
    Key := MpBytes(FAuthkey);
    Init := FunctionRef(ProcCallable(Initializer), Fork);
    Args := MpArgs(InitArgs);
    FProcess := FCtx.NewProcess(@RunServer, [@FAddress, @Key, W, @Init,
      { the arguments that RunServer expects }
      @Args, Fork, FSerializer, ServerClass <> TMpServer]);
    { the number of the process, with a better name }
    FProcess.Name := PyType + '-' + Copy(FProcess.Name,
      Pos('-', FProcess.Name) + 1, MaxInt);
    FProcess.Start;
    W.Close;
    { waits until the server is ready }
    FAddress := R.Recv;
  finally
    R.Free;
    W.Free;
  end;
  FState.FValue := msStarted;
  { so it also ends when the program just stops }
  FFinal := TFinalizer.Create(@DoShutdown, 0);
end;

procedure TMpManager.DoShutdown;
begin
  { first ask politely }
  if FProcess.IsAlive then
  begin
    Info('sending shutdown message to manager');
    try
      AskServer(FAddress, FAuthkey, FSerializer, 'shutdown', PickleTuple, PickleDict);
    except
      on Exception do
        ;
    end;
    { give it some time }
    FProcess.Join(FTimeout);
    if FProcess.IsAlive then
    begin
      Info('manager still alive');
      Info('trying to `terminate()` manager process');
      { then stop it by force }
      FProcess.Terminate;
      FProcess.Join(FTimeout);
      if FProcess.IsAlive then
      begin
        Info('manager still alive after terminate');
        { the last way, which always works }
        FProcess.Kill;
        FProcess.Join;
      end;
    end;
  end;
  FState.FValue := msShutdown;
end;

procedure TMpManager.Shutdown;
var
  F: TFinalizer;
begin
  F := TFinalizer(FFinal);
  FFinal := nil;
  { runs DoShutdown, but only once }
  if F <> nil then
    F.Call;
end;

procedure TMpManager.Join(Timeout: Double);
begin
  if FProcess <> nil then
    FProcess.Join(Timeout);
end;

function TMpManager.Ask(const Name: string; const Args: array of const):
  TPickleValue;
begin
  Result := AskServer(FAddress, FAuthkey, FSerializer, Name, MpArgs(Args), PickleDict);
end;

function TMpManager.NumberOfObjects: Integer;
begin
  Result := MpInt(Ask('number_of_objects', []));
end;

function TMpManager.DebugInfo: string;
begin
  Result := MpText(Ask('debug_info', []));
end;

function TMpManager.NewTuple(const TypeId: string; const Args,
  Kwds: TPickleValue): TMpProxy;
var
  A, R: TPickleValue;
begin
  if not HasType(TypeId) then
    raise EPyAttributeError.Create('''' + PyType + ''' object has no ' +
      'attribute ' + PythonReprStr(TypeId));
  Debug('requesting creation of a shared ' + PythonReprStr(TypeId) +
    ' object');
  { without a server there is nobody to ask }
  if FState.FValue <> msStarted then
    raise EPyAssertionError.Create('server not yet started');
  A := PickleTuple;
  PickleListAppend(A, PickleStr(TypeId));
  { the type first, then the arguments of the object }
  A.Items := Concat(A.Items, Args.Items);
  R := AskServer(FAddress, FAuthkey, FSerializer, 'create', A, Kwds);
  Result := TMpProxy(ProxyClassOf(TypeId).CreateBare);
  Result.Init(TypeId, MpText(R.Items[0]), FAddress, FAuthkey, FSerializer,
    FState, True);
  { the server had counted one for the way to here }
  Ask('decref', [Result.FId]);
end;

function TMpManager.New(const TypeId: string; const Args: array of const):
  TMpProxy;
begin
  Result := NewTuple(TypeId, MpArgs(Args), PickleDict);
end;

function TMpManager.NewList: TMpListProxy;
begin
  Result := TMpListProxy(New('list', []));
end;

function TMpManager.NewList(const Initial: TPickleValue): TMpListProxy;
begin
  Result := TMpListProxy(New('list', [@Initial]));
end;

function TMpManager.NewDict: TMpDictProxy;
begin
  Result := TMpDictProxy(New('dict', []));
end;

function TMpManager.NewDict(const Initial: TPickleValue): TMpDictProxy;
begin
  Result := TMpDictProxy(New('dict', [@Initial]));
end;

function TMpManager.NewNamespace: TMpNamespaceProxy;
begin
  Result := NewNamespace(PickleDict);
end;

function TMpManager.NewNamespace(const Attributes: TPickleValue):
  TMpNamespaceProxy;
begin
  Result := TMpNamespaceProxy(NewTuple('Namespace', PickleTuple,
    Attributes));
end;

function TMpManager.NewValue(TypeCode: Char; const V: TPickleValue):
  TMpValueProxy;
begin
  Result := TMpValueProxy(New('Value', [TypeCode, @V]));
end;

function TMpManager.NewArray(TypeCode: Char; const V: TPickleValue):
  TMpArrayProxy;
begin
  Result := TMpArrayProxy(New('Array', [TypeCode, @V]));
end;

function TMpManager.NewQueue(MaxSize: Integer): TMpQueueProxy;
begin
  Result := TMpQueueProxy(New('Queue', [MaxSize]));
end;

function TMpManager.NewJoinableQueue(MaxSize: Integer): TMpQueueProxy;
begin
  Result := TMpQueueProxy(New('JoinableQueue', [MaxSize]));
end;

function TMpManager.NewEvent: TMpEventProxy;
begin
  Result := TMpEventProxy(New('Event', []));
end;

function TMpManager.NewLock: TMpAcquirerProxy;
begin
  Result := TMpAcquirerProxy(New('Lock', []));
end;

function TMpManager.NewRLock: TMpAcquirerProxy;
begin
  Result := TMpAcquirerProxy(New('RLock', []));
end;

function TMpManager.NewSemaphore(Value: Integer): TMpAcquirerProxy;
begin
  Result := TMpAcquirerProxy(New('Semaphore', [Value]));
end;

function TMpManager.NewBoundedSemaphore(Value: Integer):
  TMpAcquirerProxy;
begin
  Result := TMpAcquirerProxy(New('BoundedSemaphore', [Value]));
end;

function TMpManager.NewCondition: TMpConditionProxy;
begin
  Result := TMpConditionProxy(New('Condition', []));
end;

function TMpManager.NewBarrier(Parties: Integer; Timeout: Double):
  TMpBarrierProxy;
var
  T: TPickleValue;
begin
  T := NoneOr(Timeout);
  { the action cannot be sent, so it is nil }
  Result := TMpBarrierProxy(New('Barrier', [Parties, nil, @T]));
end;

function TMpManager.NewPool(Processes: Integer; Initializer: TMpProc):
  TMpPoolProxy;
begin
  Result := NewPool(Processes, Initializer, []);
end;

function TMpManager.NewPool(Processes: Integer; Initializer: TMpProc;
  const InitArgs: array of const; MaxTasksPerChild: Integer): TMpPoolProxy;
var
  N, Init, Args, Tasks: TPickleValue;
begin
  N := PickleNone;
  if Processes <> MP_CPUS then
    N := PickleInt(Processes);
  Init := FunctionName(ProcCallable(Initializer));
  Args := MpArgs(InitArgs);
  Tasks := PickleNone;
  if MaxTasksPerChild <> 0 then
    Tasks := PickleInt(MaxTasksPerChild);
  Result := TMpPoolProxy(New('Pool', [@N, @Init, @Args, @Tasks]));
end;

procedure InitManaged; forward;

procedure InitManagers;
begin
  MpRegister('_run_server', @RunServer);
  MpRegisterManaged('Queue', TManagedQueue, TMpQueueProxy);
  MpRegisterManaged('JoinableQueue', TManagedQueue, TMpQueueProxy);
  MpRegisterManaged('Event', TManagedEvent, TMpEventProxy);
  MpRegisterManaged('Lock', TManagedLock, TMpAcquirerProxy);
  MpRegisterManaged('RLock', TManagedRLock, TMpAcquirerProxy);
  MpRegisterManaged('Semaphore', TManagedSemaphore, TMpAcquirerProxy);
  MpRegisterManaged('BoundedSemaphore', TManagedBounded,
    TMpAcquirerProxy);
  MpRegisterManaged('Condition', TManagedCondition, TMpConditionProxy);
  MpRegisterManaged('Barrier', TManagedBarrier, TMpBarrierProxy);
  MpRegisterManaged('list', TManagedList, TMpListProxy);
  MpRegisterManaged('dict', TManagedDict, TMpDictProxy);
  MpRegisterManaged('Value', TManagedValue, TMpValueProxy);
  MpRegisterManaged('Array', TManagedArray, TMpArrayProxy);
  MpRegisterManaged('Namespace', TManagedNamespace, TMpNamespaceProxy);
  { no class: these are only made by __iter__ }
  MpRegisterManaged('Iterator', TMpManagedClass(nil), TMpIteratorProxy);
  MpRegisterClass(TMpProxy);
  InitManaged;
end;
