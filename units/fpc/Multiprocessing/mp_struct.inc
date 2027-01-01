{ sharedctypes.py with structures, and what it takes from ctypes }

var
  { those that came from other processes }
  StructTypes: array of TMpStructType;

{ ---- types ---- }

constructor TMpStructType.Create(const AName: string; AUnion: Boolean);
begin
  inherited Create;
  FName := AName;
  FUnion := AUnion;
  FAlign := 1;
end;

function TMpStructType.IndexOf(const AName: string): Integer;
begin
  { a name that comes twice stands for the last one }
  Result := High(FFields);
  while (Result >= 0) and (FFields[Result].Name <> AName) do
    Dec(Result);
end;

function TMpStructType.FieldNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FFields));
  for I := 0 to High(Result) do
    Result[I] := FFields[I].Name;
end;

{ ASize and AAlign are those of one element }
procedure TMpStructType.AddField(const F: TMpStructField; ASize: Int64;
  AAlign: Integer);
var
  Stop: Int64;
  I: Integer;
begin
  I := Length(FFields);
  SetLength(FFields, I + 1);
  FFields[I] := F;
  { behind the field before it, where the system can read it }
  if (I > 0) and not FUnion then
  begin
    Stop := FFields[I - 1].Offset;
    with FFields[I - 1] do
      if Struct <> nil then
        Stop := Stop + Struct.FSize * Abs(Count)
      else
        Stop := Stop + CTypeSize(TypeCode) * Abs(Count);
    FFields[I].Offset := RoundUp(Stop, AAlign);
  end;
  { the whole can be used in an array }
  FAlign := Max(FAlign, AAlign);
  FSize := Max(FSize, FFields[I].Offset + ASize * Abs(F.Count));
  FSize := RoundUp(FSize, FAlign);
end;

function TMpStructType.Field(const AName: string; ATypeCode: Char;
  Count: Int64): TMpStructType;
var
  F: TMpStructField;
begin
  if Pos(ATypeCode, TYPE_CODES) = 0 then
    raise EPyTypeError.Create('second item in _fields_ tuple (index ' +
      IntToStr(Length(FFields)) + ') must be a C type');
  F.Name := AName;
  F.TypeCode := ATypeCode;
  F.Struct := nil;
  F.Count := Count;
  F.Offset := 0;
  AddField(F, CTypeSize(ATypeCode), CTypeSize(ATypeCode));
  Result := Self;
end;

function TMpStructType.Field(const AName: string; AStruct: TMpStructType;
  Count: Int64): TMpStructType;
var
  F: TMpStructField;
begin
  F.Name := AName;
  F.TypeCode := #0;
  F.Struct := AStruct;
  F.Count := Count;
  F.Offset := 0;
  AddField(F, AStruct.FSize, AStruct.FAlign);
  Result := Self;
end;

{ Python finds the class by its name; here the fields go with it }
function TMpStructType.GetState: TPickleValue;
var
  L, T: TPickleValue;
  I: Integer;
begin
  L := PickleList;
  for I := 0 to High(FFields) do
  begin
    if FFields[I].Struct <> nil then
      T := FFields[I].Struct.GetState
    else
      T := PickleStr(FFields[I].TypeCode);
    PickleListAppend(L, MpArgs([FFields[I].Name, @T, FFields[I].Count]));
  end;
  Result := MpArgs([FName, FUnion, @L]);
end;

function TypeOfState(const State: TPickleValue): TMpStructType;
var
  I: Integer;
begin
  EnterCriticalSection(BaseLock);
  try
    for I := 0 to High(StructTypes) do
      if MpEqual(StructTypes[I].GetState, State) then
        Exit(StructTypes[I]);
    Result := TMpStructType.CreateState(State);
    SetLength(StructTypes, Length(StructTypes) + 1);
    StructTypes[High(StructTypes)] := Result;
  finally
    LeaveCriticalSection(BaseLock);
  end;
end;

constructor TMpStructType.CreateState(const State: TPickleValue);
var
  I: Integer;
  F: TPickleValue;
begin
  Create(State.Items[0].StringValue, State.Items[1].BoolValue);
  for I := 0 to High(State.Items[2].Items) do
  begin
    F := State.Items[2].Items[I];
    if F.Items[1].Kind = pkStr then
      Field(F.Items[0].StringValue, F.Items[1].StringValue[1],
        MpInt(F.Items[2]))
    else
      Field(F.Items[0].StringValue, TypeOfState(F.Items[1]),
        MpInt(F.Items[2]));
  end;
end;

{ ---- the values of fields ---- }

procedure StoreStruct(T: TMpStructType; P: PByte; const V: TPickleValue);
  forward;

function LoadStruct(T: TMpStructType; P: PByte): TPickleValue; forward;

function LoadField(const F: TMpStructField; P: PByte): TPickleValue;
var
  I, N: Int64;
  S: string;
begin
  if F.Count < 0 then
  begin
    if F.Struct <> nil then
      Exit(LoadStruct(F.Struct, P));
    Exit(LoadItem(F.TypeCode, P));
  end;
  { texts end at the first zero }
  if F.TypeCode = 'c' then
  begin
    N := 0;
    while (N < F.Count) and (P[N] <> 0) do
      Inc(N);
    SetString(S, PChar(P), N);
    Exit(MpBytes(S));
  end;
  if F.TypeCode = 'u' then
  begin
    S := '';
    for I := 0 to F.Count - 1 do
    begin
      if LoadItem('u', P + I * CTypeSize('u')).StringValue = #0 then
        Break;
      S := S + LoadItem('u', P + I * CTypeSize('u')).StringValue;
    end;
    Exit(PickleStr(S));
  end;
  Result := PickleList;
  for I := 0 to F.Count - 1 do
    if F.Struct <> nil then
      PickleListAppend(Result, LoadStruct(F.Struct, P + I *
        F.Struct.FSize))
    else
      PickleListAppend(Result, LoadItem(F.TypeCode, P + I *
        CTypeSize(F.TypeCode)));
end;

{ an exception for a part names the type of the part }
function ErrorIn(const Name: string; E: Exception): Exception;
begin
  Result := EPyRuntimeError.Create('(' + Name + ') ' + MpExcName(E) + ': ' +
    E.Message);
end;

procedure StorePart(T: TMpStructType; P: PByte; const V: TPickleValue);
var
  Fresh: TByteArray;
begin
  if not (V.Kind in [pkTuple, pkList]) then
    raise EPyTypeError.Create('expected ' + T.FName + ' instance, got ' +
      MpTypeName(V));
  { a new one with zeros, which replaces the old one if all went well }
  Fresh := nil;
  SetLength(Fresh, T.FSize + 1);
  try
    StoreStruct(T, PByte(Fresh), V);
  except
    on E: Exception do
      raise ErrorIn(T.FName, E);
  end;
  Move(Fresh[0], P^, T.FSize);
end;

procedure StoreArray(const F: TMpStructField; P: PByte;
  const V: TPickleValue);
var
  I: Integer;
begin
  if Length(V.Items) > F.Count then
    raise EPyIndexError.Create('invalid index');
  for I := 0 to High(V.Items) do
    if F.Struct <> nil then
      StorePart(F.Struct, P + I * F.Struct.FSize, V.Items[I])
    else
      StoreBits(F.TypeCode, P + I * CTypeSize(F.TypeCode),
        ItemBits(F.TypeCode, V.Items[I]));
end;

procedure StoreField(const F: TMpStructField; P: PByte;
  const V: TPickleValue);
var
  Name: string;
  Fresh: TByteArray;
  Chars: TStringArray;
  I: Int64;
begin
  if F.Count < 0 then
  begin
    if F.Struct <> nil then
      StorePart(F.Struct, P, V)
    else
      StoreBits(F.TypeCode, P, ItemBits(F.TypeCode, V));
    Exit;
  end;
  if F.TypeCode = 'c' then
  begin
    if V.Kind <> pkBytes then
      raise EPyTypeError.Create('expected bytes, ' + MpTypeName(V) +
        ' found');
    if Length(V.DataValue) > F.Count then
      raise EPyValueError.Create(Format('bytes too long (%d, maximum ' +
        'length %d)', [Length(V.DataValue), F.Count]));
    if V.DataValue <> nil then
      Move(V.DataValue[0], P^, Length(V.DataValue));
    { the zero only if there is room for it }
    if Length(V.DataValue) < F.Count then
      P[Length(V.DataValue)] := 0;
    Exit;
  end;
  if F.TypeCode = 'u' then
  begin
    if V.Kind <> pkStr then
      raise EPyTypeError.Create('unicode string expected instead of ' +
        MpTypeName(V) + ' instance');
    Chars := SplitChars(V.StringValue);
    if Length(Chars) > F.Count then
      raise EPyValueError.Create(Format('string too long (%d, maximum ' +
        'length %d)', [Length(Chars), F.Count]));
    for I := 0 to High(Chars) do
      StoreBits('u', P + I * CTypeSize('u'), CodePoint(Chars[I]));
    if Length(Chars) < F.Count then
      StoreBits('u', P + Length(Chars) * CTypeSize('u'), 0);
    Exit;
  end;
  if F.Struct <> nil then
    Name := F.Struct.FName
  else
    Name := CTypeName(F.TypeCode);
  Name := Format('%s_Array_%d', [Name, F.Count]);
  if not (V.Kind in [pkTuple, pkList]) then
    raise EPyTypeError.Create('expected ' + Name + ' instance, got ' +
      MpTypeName(V));
  if F.Struct <> nil then
    I := F.Struct.FSize * F.Count
  else
    I := CTypeSize(F.TypeCode) * F.Count;
  Fresh := nil;
  SetLength(Fresh, I + 1);
  try
    StoreArray(F, PByte(Fresh), V);
  except
    on E: Exception do
      raise ErrorIn(Name, E);
  end;
  Move(Fresh[0], P^, I);
end;

function LoadStruct(T: TMpStructType; P: PByte): TPickleValue;
var
  I: Integer;
begin
  Result := PickleTuple;
  for I := 0 to High(T.FFields) do
    PickleListAppend(Result, LoadField(T.FFields[I],
      P + T.FFields[I].Offset));
end;

procedure StoreStruct(T: TMpStructType; P: PByte; const V: TPickleValue);
var
  I: Integer;
begin
  if Length(V.Items) > Length(T.FFields) then
    raise EPyTypeError.Create('too many initializers');
  for I := 0 to High(V.Items) do
    StoreField(T.FFields[I], P + T.FFields[I].Offset, V.Items[I]);
end;

{ ---- raw objects ---- }

constructor TMpRawStruct.CreateTuple(AType: TMpStructType;
  const Values: TPickleValue);
begin
  inherited Create;
  FType := AType;
  FLength := -1;
  AllocateBytes(AType.FSize);
  Assign(Values);
end;

constructor TMpRawStruct.Create(AType: TMpStructType;
  const Values: array of const);
begin
  CreateTuple(AType, MpArgs(Values));
end;

constructor TMpRawStruct.CreatePart(AType: TMpStructType; P: Pointer);
begin
  inherited Create;
  FType := AType;
  FLength := -1;
  FPart := P;
end;

function TMpRawStruct.GetData: Pointer;
begin
  Result := FPart;
  if Result = nil then
    Result := inherited GetData;
end;

function TMpRawStruct.CName: string;
begin
  Result := FType.FName;
end;

function TMpRawStruct.GetState: TPickleValue;
var
  T: TPickleValue;
begin
  AssertSpawning;
  if FPart <> nil then
    raise EPyAttributeError.Create('''' + CName + ''' object has no ' +
      'attribute ''_wrapper''');
  T := FType.GetState;
  Result := MpArgs([@T, FBuffer]);
end;

procedure TMpRawStruct.SetState(const State: TPickleValue);
begin
  FType := TypeOfState(State.Items[0]);
  FLength := -1;
  FBuffer := TMpBuffer(MpObj(State.Items[1]));
end;

procedure TMpRawStruct.Assign(const Values: TPickleValue);
begin
  StoreStruct(FType, Data, Values);
end;

function TMpRawStruct.Locate(const AName: string): Integer;
begin
  Result := FType.IndexOf(AName);
  if Result < 0 then
    raise EPyAttributeError.Create('''' + CName + ''' object has no ' +
      'attribute ' + PythonReprStr(AName));
end;

function TMpRawStruct.GetField(const AName: string): TPickleValue;
begin
  with FType.FFields[Locate(AName)] do
    Result := LoadField(FType.FFields[Locate(AName)],
      PByte(Data) + Offset);
end;

procedure TMpRawStruct.SetField(const AName: string;
  const V: TPickleValue);
var
  I: Integer;
begin
  I := Locate(AName);
  StoreField(FType.FFields[I], PByte(Data) + FType.FFields[I].Offset, V);
end;

function TMpRawStruct.Part(const AName: string; I: Int64): TMpRawStruct;
var
  F: TMpStructField;
begin
  F := FType.FFields[Locate(AName)];
  if F.Struct = nil then
    raise EPyTypeError.Create('field ' + PythonReprStr(AName) +
      ' is not a structure');
  if (I < 0) or (I >= Abs(F.Count)) then
    raise EPyIndexError.Create('invalid index');
  Result := TMpRawStruct.CreatePart(F.Struct, PByte(Data) + F.Offset +
    I * F.Struct.FSize);
end;

function StructRepr(const Name: string; Obj: TObject): string;
begin
  Result := Format('<__main__.%s object at 0x%s>', [Name,
    LowerCase(HexStr(PtrUInt(Obj), 12))]);
end;

function TMpRawStruct.Repr: string;
begin
  Result := StructRepr(CName, Self);
end;

constructor TMpRawStructArray.Create(AType: TMpStructType; ALength: Int64);
begin
  inherited Create;
  if ALength < 0 then
    raise EPyValueError.Create('Array length must be >= 0, not ' +
      IntToStr(ALength));
  FType := AType;
  FLength := ALength;
  AllocateBytes(AType.FSize * ALength);
end;

constructor TMpRawStructArray.Create(AType: TMpStructType;
  const Initial: TPickleValue);
var
  L: TPickleValue;
  I: Integer;
begin
  L := ItemsOf(Initial);
  Create(AType, Length(L.Items));
  for I := 0 to High(L.Items) do
    StorePart(AType, PByte(Data) + I * AType.FSize, L.Items[I]);
end;

destructor TMpRawStructArray.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    FItems[I].Free;
  inherited Destroy;
end;

function TMpRawStructArray.CName: string;
begin
  Result := Format('%s_Array_%d', [FType.FName, FLength]);
end;

function TMpRawStructArray.GetState: TPickleValue;
var
  T: TPickleValue;
begin
  AssertSpawning;
  T := FType.GetState;
  Result := MpArgs([@T, FLength, FBuffer]);
end;

procedure TMpRawStructArray.SetState(const State: TPickleValue);
begin
  FType := TypeOfState(State.Items[0]);
  FLength := MpInt(State.Items[1]);
  FBuffer := TMpBuffer(MpObj(State.Items[2]));
end;

function TMpRawStructArray.GetItem(I: Int64): TMpRawStruct;
begin
  if I < 0 then
    I := I + FLength;
  if (I < 0) or (I >= FLength) then
    raise EPyIndexError.Create('invalid index');
  { each is made when it is used first }
  EnterCriticalSection(BaseLock);
  if FItems = nil then
    SetLength(FItems, FLength);
  if FItems[I] = nil then
    FItems[I] := TMpRawStruct.CreatePart(FType, PByte(Data) + I *
      FType.FSize);
  Result := FItems[I];
  LeaveCriticalSection(BaseLock);
end;

function TMpRawStructArray.Repr: string;
begin
  Result := StructRepr(CName, Self);
end;

{ ---- with a lock ---- }

constructor TMpStruct.Create(AType: TMpStructType;
  const Values: array of const; ALock: TMpSemLock; ACtx: TMpContext);
begin
  inherited Create;
  FObj := TMpRawStruct.Create(AType, Values);
  Init(ALock, ACtx);
end;

function TMpStruct.GetObj: TMpRawStruct;
begin
  Result := TMpRawStruct(FObj);
end;

function TMpStruct.PyType: string;
begin
  Result := 'Synchronized' + Obj.CName;
end;

function TMpStruct.GetField(const AName: string): TPickleValue;
begin
  if Obj.FType.IndexOf(AName) < 0 then
    raise EPyAttributeError.Create('''' + PyType + ''' object has no ' +
      'attribute ' + PythonReprStr(AName));
  Acquire;
  try
    Result := Obj.GetField(AName);
  finally
    Release;
  end;
end;

procedure TMpStruct.SetField(const AName: string; const V: TPickleValue);
begin
  Acquire;
  try
    Obj.SetField(AName, V);
  finally
    Release;
  end;
end;

constructor TMpStructArray.Create(AType: TMpStructType;
  const Initial: TPickleValue; ALock: TMpSemLock; ACtx: TMpContext);
begin
  inherited Create;
  FObj := TMpRawStructArray.Create(AType, Initial);
  Init(ALock, ACtx);
end;

constructor TMpStructArray.Create(AType: TMpStructType; ALength: Int64);
begin
  inherited Create;
  FObj := TMpRawStructArray.Create(AType, ALength);
  Init(nil, nil);
end;

function TMpStructArray.PyType: string;
begin
  Result := 'SynchronizedArray';
end;

function TMpStructArray.GetObj: TMpRawStructArray;
begin
  Result := TMpRawStructArray(FObj);
end;

function TMpStructArray.GetLen: Int64;
begin
  Result := Obj.Len;
end;

function TMpStructArray.GetItem(I: Int64): TMpRawStruct;
begin
  Acquire;
  try
    Result := Obj[I];
  finally
    Release;
  end;
end;

{ ---- copy ---- }

function MpCopyRaw(Obj: TMpRaw): TMpRaw;
begin
  Result := TMpRaw(TMpObjectClass(Obj.ClassType).CreateBare);
  Result.FTypeCode := Obj.FTypeCode;
  Result.FItemSize := Obj.FItemSize;
  Result.FLength := Obj.FLength;
  if Obj is TMpRawStruct then
    TMpRawStruct(Result).FType := TMpRawStruct(Obj).FType
  else if Obj is TMpRawStructArray then
    TMpRawStructArray(Result).FType := TMpRawStructArray(Obj).FType;
  Result.AllocateBytes(Obj.ByteSize);
  Move(Obj.Data^, Result.Data^, Obj.ByteSize);
end;

procedure InitStructs;
begin
  MpRegisterClass(TMpRawStruct);
  MpRegisterClass(TMpRawStructArray);
  MpRegisterClass(TMpStruct);
  MpRegisterClass(TMpStructArray);
end;

procedure DoneStructs;
var
  I: Integer;
begin
  for I := 0 to High(StructTypes) do
    StructTypes[I].Free;
  StructTypes := nil;
end;
