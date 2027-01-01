{ The class Unpickler of Modules/_pickle.c. A part of PickleObjects. }

{ ---- TUnpickler: the stream ---- }

constructor TUnpickler.Create(AGraph: TPickleGraph; AStream: TStream;
  AFixImports: Boolean; const AEncoding, AErrors: string);
begin
  inherited Create;
  FGraph := AGraph;
  FStream := AStream;
  FFixImports := AFixImports;
  FEncoding := AEncoding;
  FErrors := AErrors;
  { these can go back to the end of the pickle }
  FSeekable := (AStream is TCustomMemoryStream) or
    (AStream is TFileStream) or (AStream is TStringStream);
  FMade := TFPList.Create;
end;

destructor TUnpickler.Destroy;
begin
  FMade.Free;
  inherited Destroy;
end;

procedure TUnpickler.SetBuffers(const ABuffers: array of TPickleArg);
var
  N: Integer;
begin
  FHasBuffers := True;
  FNextBuffer := 0;
  SetLength(FBuffers, Length(ABuffers));
  for N := 0 to High(ABuffers) do
    FBuffers[N] := FGraph.Arg(ABuffers[N]);
end;

{ makes sure that N more bytes are in FData; False if there are not so
  many }
function TUnpickler.Fill(N: Int64): Boolean;
const
  CHUNK = 65536;
var
  Want: Int64;
  Got: LongInt;
begin
  Result := FLen - FPos >= N;
  if Result then
    Exit;
  { first the size, so that no memory is taken for nothing }
  if FSeekable and (N - (FLen - FPos) > FStream.Size - FStream.Position) then
    Exit;
  { what was read is not needed any more }
  System.Delete(FData, 1, FPos);
  FLen := FLen - FPos;
  FPos := 0;
  while FLen < N do
  begin
    Want := N - FLen;
    { read more at once where it can be given back }
    if (Want > CHUNK) or FSeekable then
      Want := CHUNK;
    SetLength(FData, FLen + Want);
    Got := FStream.Read(FData[FLen + 1], Want);
    FLen := FLen + Got;
    SetLength(FData, FLen);
    if Got <= 0 then
      Exit;
  end;
  Result := True;
end;

function TUnpickler.ReadRaw(N: Int64): TByteArray;
begin
  Result := nil;
  if N > High(Int64) - FPos then
    raise EUnpicklingError.Create('read would overflow (invalid bytecode)');
  if not Fill(N) then
    raise EUnpicklingError.Create('pickle data was truncated');
  SetLength(Result, N);
  if N > 0 then
    Move(FData[FPos + 1], Result[0], N);
  FPos := FPos + N;
end;

function TUnpickler.ReadByte: Integer;
begin
  if not Fill(1) then
    raise EUnpicklingError.Create('pickle data was truncated');
  Inc(FPos);
  Result := Ord(FData[FPos]);
end;

function TUnpickler.ReadUInt(N: Integer): UInt64;
var
  Data: TByteArray;
  I: Integer;
begin
  Data := ReadRaw(N);
  Result := 0;
  { the low byte comes first in the data }
  for I := N - 1 downto 0 do
    Result := (Result shl 8) or Data[I];
end;

{ a line with its end }
function TUnpickler.ReadLine: TByteArray;
var
  Size: Int64;
begin
  Size := 1;
  repeat
    if not Fill(Size) then
      raise EUnpicklingError.Create('pickle data was truncated');
    if FData[FPos + Size] = #10 then
      Break;
    Inc(Size);
  until False;
  Result := ReadRaw(Size);
end;

function TUnpickler.ReadName(Ascii: Boolean): string;
var
  Data: TByteArray;
begin
  Data := ReadLine;
  { only the line end }
  if Length(Data) < 2 then
    raise EUnpicklingError.Create('pickle data was truncated');
  SetLength(Data, Length(Data) - 1);
  if Ascii then
    PickleCodec.CheckAscii(Data)
  else
    PickleCodec.CheckUtf8(Data, False);
  Result := PickleCodec.BytesToText(Data);
end;

{ ---- TUnpickler: the stack and the memo ---- }

{ the lowest place that belongs to the innermost mark }
function TUnpickler.Fence: Integer;
begin
  Result := 0;
  if Length(FMarks) > 0 then
    Result := FMarks[High(FMarks)];
end;

procedure TUnpickler.Underflow;
begin
  { there are values, but only below the mark }
  if Length(FMarks) > 0 then
    raise EUnpicklingError.Create('unexpected MARK found');
  raise EUnpicklingError.Create('unpickling stack underflow');
end;

procedure TUnpickler.Push(O: TPickleObject);
begin
  if FTop = Length(FStack) then
    SetLength(FStack, FTop * 2 + 16);
  FStack[FTop] := O;
  Inc(FTop);
end;

function TUnpickler.Pop: TPickleObject;
begin
  if FTop <= Fence then
    Underflow;
  Dec(FTop);
  Result := FStack[FTop];
end;

{ takes the innermost mark away, with the objects above it }
function TUnpickler.Marker: TPickleObjectArray;
var
  At: Integer;
begin
  if Length(FMarks) = 0 then
    raise EUnpicklingError.Create('could not find MARK');
  At := Fence;
  SetLength(FMarks, Length(FMarks) - 1);
  Result := Copy(FStack, At, FTop - At);
  FTop := At;
end;

procedure TUnpickler.MemoPut(Number: Int64; O: TPickleObject);
begin
  if Number > 1000000 + 2 * Int64(FMemoCount) then
  begin
    { too far away for an array }
    if FFar = nil then
      FFar := FGraph.Dict;
    if FFar.Lookup(Number) = nil then
      Inc(FMemoCount);
    PutPair(FFar, FGraph.Int(Number), O);
    Exit;
  end;
  if Number >= Length(FMemo) then
    SetLength(FMemo, Number * 2 + 32);
  if FMemo[Number] = nil then
    Inc(FMemoCount);
  FMemo[Number] := O;
end;

function TUnpickler.MemoGet(Number: Int64): TPickleObject;
begin
  Result := nil;
  if (Number >= 0) and (Number < Length(FMemo)) then
    Result := FMemo[Number];
  if (Result = nil) and (FFar <> nil) then
    Result := FFar.Lookup(Number);
  if Result = nil then
    raise EUnpicklingError.Create(Format(
      'Memo value not found at index %d', [Number]));
end;

procedure TUnpickler.PutTop(Number: Int64);
begin
  if FTop <= Fence then
    Underflow;
  MemoPut(Number, FStack[FTop - 1]);
end;

{ ---- TUnpickler: what programs can change ---- }

function TUnpickler.PersistentLoad(Pid: TPickleObject): TPickleObject;
begin
  Result := nil;
  if Pid = nil then ;
  raise EUnpicklingError.Create('A load persistent id instruction was ' +
    'encountered, but no persistent_load function was specified.');
end;

function TUnpickler.FindClass(const AModule, AName: string): TPickleObject;
begin
  { only the protocols from 4 on have names with points }
  if (FProto < 4) and (Pos('.', AName) > 0) then
    raise EPickleAttributeError.Create('Can''t get attribute ''' + AName +
      ''' on <module ''' + AModule + '''>');
  Result := FGraph.Global(AModule, AName);
end;

procedure RenameFor3(var AModule, AName: string);
var
  N: Integer;
begin
  for N := 0 to High(NamesTo3) do
    if (NamesTo3[N, 0] = AModule) and (NamesTo3[N, 1] = AName) then
    begin
      AModule := NamesTo3[N, 2];
      AName := NamesTo3[N, 3];
      Exit;
    end;
  for N := 0 to High(ModulesTo3) do
    if ModulesTo3[N, 0] = AModule then
    begin
      AModule := ModulesTo3[N, 1];
      Exit;
    end;
end;

function FindGlobal(U: TUnpickler; AModule, AName: string): TPickleObject;
begin
  { the names that Python 2 had }
  if (U.FProto < 3) and U.FFixImports then
    RenameFor3(AModule, AName);
  Result := U.FindClass(AModule, AName);
end;

{ ---- TUnpickler: texts ---- }

{ a string of Python 2 }
function TUnpickler.TextOf(const Data: TByteArray): TPickleObject;
begin
  if FEncoding = 'bytes' then
    Exit(FGraph.Bytes(Data));
  if (FEncoding = 'ASCII') and (FErrors = 'strict') then
  begin
    PickleCodec.CheckAscii(Data);
    Exit(FGraph.Str(PickleCodec.BytesToText(Data)));
  end;
  Result := FGraph.Str(Codecs.CodecDecodeBytes(Data, FEncoding, FErrors));
end;

{ ---- TUnpickler: growing containers ---- }

function ByteOf(O: TPickleObject): Char;
var
  V: Int64;
begin
  if not (O.FKind in [poInt, poBool]) then
    raise EPickleTypeError.Create('''' + O.TypeName +
      ''' object cannot be interpreted as an integer');
  if not BigNum.BigTryToInt64(O.FNumber, V) or (V < 0) or (V > 255) then
    raise EPickleValueError.Create('byte must be in range(0, 256)');
  Result := Chr(V);
end;

procedure NoAttribute(O: TPickleObject; const Name: string);
begin
  raise EPickleAttributeError.Create('''' + O.TypeName +
    ''' object has no attribute ''' + Name + '''');
end;

procedure TUnpickler.DoAppend(const AItems: TPickleObjectArray);
var
  Target: TPickleObject;
  N: Integer;
begin
  Target := FStack[FTop - 1];
  case Target.FKind of
    poList, poInstance:
      for N := 0 to High(AItems) do
        Target.Append(AItems[N]);
    poByteArray:
      for N := 0 to High(AItems) do
        Target.FText := Target.FText + ByteOf(AItems[N]);
  else
    NoAttribute(Target, 'append');
  end;
end;

{ the place of an item; -1 if it is outside }
function PlaceOf(Key: TPickleObject; Len: Integer; const What: string):
  Integer;
var
  V: Int64;
begin
  if not (Key.FKind in [poInt, poBool]) then
    raise EPickleTypeError.Create(What +
      ' indices must be integers or slices, not ' + Key.TypeName);
  if not BigNum.BigTryToInt64(Key.FNumber, V) then
    raise PickleCodec.EPickleIndexError.Create(
      'cannot fit ''int'' into an index-sized integer');
  { count from the end }
  if V < 0 then
    V := V + Len;
  if (V < 0) or (V >= Len) then
    Exit(-1);
  Result := V;
end;

procedure TUnpickler.DoSetItems(const AItems: TPickleObjectArray);
var
  Target, Key, Value: TPickleObject;
  N, At: Integer;
begin
  Target := FStack[FTop - 1];
  { key and value stand side by side }
  for N := 0 to Length(AItems) div 2 - 1 do
  begin
    Key := AItems[N * 2];
    Value := AItems[N * 2 + 1];
    case Target.FKind of
      poDict, poInstance:
        Target.Put(Key, Value);
      poList:
        begin
          At := PlaceOf(Key, Target.FCount, 'list');
          if At < 0 then
            raise PickleCodec.EPickleIndexError.Create(
              'list assignment index out of range');
          Target.FItems[At] := Value;
        end;
      poByteArray:
        begin
          At := PlaceOf(Key, Length(Target.FText), 'bytearray');
          if At < 0 then
            raise PickleCodec.EPickleIndexError.Create(
              'bytearray index out of range');
          Target.FText[At + 1] := ByteOf(Value);
        end;
    else
      raise EPickleTypeError.Create('''' + Target.TypeName +
        ''' object does not support item assignment');
    end;
  end;
end;

procedure TUnpickler.DoAddItems(const AItems: TPickleObjectArray);
var
  Target: TPickleObject;
  N: Integer;
begin
  Target := FStack[FTop - 1];
  if Target.FKind <> poSet then
    NoAttribute(Target, 'add');
  for N := 0 to High(AItems) do
    AddItem(Target, AItems[N]);
end;

{ ---- TUnpickler: objects of classes ---- }

{ gives an instance the Pascal object of its class }
procedure TUnpickler.MakeObject(O: TPickleObject);
var
  Info: TPickleClassInfo;
  Obj: TObject;
begin
  if (O.FObj <> nil) or (O.FCls.FKind <> poGlobal) then
    Exit;
  Info := FindPickleClass(O.FCls.FModule, O.FCls.FText);
  if Info = nil then
    Exit;
  O.FListItems := Info.Base = poList;
  O.FDictItems := Info.Base = poDict;
  if Info.PascalClass = nil then
    Exit;
  if Assigned(Info.OnMake) then
    Obj := Info.OnMake(O.FCls, O.FArgs)
  else
    Obj := Info.PascalClass.Create;
  if Obj = nil then
    Exit;
  FMade.Add(Obj);
  FGraph.KeepWrapped(Obj, O);
end;

function TUnpickler.Instantiate(ACls, AArgs: TPickleObject): TPickleObject;
begin
  if AArgs.FCount > 0 then
    Exit(CallObject(ACls, AArgs));
  if ACls.FKind <> poGlobal then
    raise EPickleTypeError.Create('''' + ACls.TypeName +
      ''' object is not callable');
  Result := MakeInstance(FGraph, ACls, AArgs, phNew);
  MakeObject(Result);
end;

{ copyreg._reconstructor(cls, base, state) }
function TUnpickler.Reconstruct(AArgs: TPickleObject): TPickleObject;
var
  Base, Value: TPickleObject;
  Info: TPickleClassInfo;
  N: Integer;
begin
  if (AArgs.FCount <> 3) or (AArgs.FItems[0].FKind <> poGlobal) or
    (AArgs.FItems[1].FKind <> poGlobal) then
    raise EPickleTypeError.Create(
      'unsupported _reconstructor() arguments in pickle');
  Base := AArgs.FItems[1];
  Value := AArgs.FItems[2];
  Result := MakeInstance(FGraph, AArgs.FItems[0], FGraph.FEmptyTuple, phNew);
  Info := FindPickleClass(Result.FCls.FModule, Result.FCls.FText);
  if Base.FText <> 'object' then
    case Value.FKind of
      poList, poDict: ;
      poTuple:
        if (Info <> nil) and Info.NamedTuple then
          Result.FArgs := Value
        else
          Result.FArgs := FGraph.Tuple([Value]);
    else
      Result.FArgs := FGraph.Tuple([Value]);
    end;
  MakeObject(Result);
  if Base.FText = 'object' then
    Exit;
  for N := 0 to Value.FCount - 1 do
    if Value.FKind = poList then
      Result.Append(Value.FItems[N])
    else if Value.FKind = poDict then
      Result.Put(Value.FItems[N], Value.FValues[N]);
  Result.FListItems := Value.FKind = poList;
  Result.FDictItems := Value.FKind = poDict;
end;

function EndsWith(const S, Part: string): Boolean;
begin
  Result := (Length(S) >= Length(Part)) and
    (Copy(S, Length(S) - Length(Part) + 1, Length(Part)) = Part);
end;

function TUnpickler.CallObject(Func, AArgs: TPickleObject): TPickleObject;
var
  Key: string;
  First, Part: TPickleObject;
  Own: TPickleFunction;
  N: Integer;
  V: Pickle.TPickleValue;

  procedure NeedArgs(Least, Most: Integer);
  begin
    if (AArgs.FCount < Least) or (AArgs.FCount > Most) then
      raise EPickleTypeError.Create(Func.FText +
        '() got a wrong number of arguments in a pickle');
  end;

begin
  if AArgs.FKind <> poTuple then
    raise EPickleTypeError.Create('argument list must be a tuple');
  if not (Func.FKind in [poGlobal, poInstance]) then
    raise EPickleTypeError.Create('''' + Func.TypeName +
      ''' object is not callable');
  First := nil;
  if AArgs.FCount > 0 then
    First := AArgs.FItems[0];
  if Func.FKind = poInstance then
  begin
    { functools.partial(cls.__new__, cls, *args, **kwargs)() is how
      protocols 2 and 3 write arguments with names }
    Part := Func.FState;
    if (AArgs.FCount = 0) and (Func.FCls.FText = 'partial') and
      (Part <> nil) and (Part.FKind = poTuple) and (Part.FCount = 4) and
      (Part.FItems[0].FKind = poGlobal) and
      EndsWith(Part.FItems[0].FText, '.__new__') and
      (Part.FItems[1].FKind = poTuple) and (Part.FItems[1].FCount > 0) and
      (Part.FItems[2].FKind = poDict) then
    begin
      Result := MakeInstance(FGraph, Part.FItems[1].FItems[0],
        TupleOf(FGraph, Copy(Part.FItems[1].FItems, 0,
        Part.FItems[1].FCount), 1), phNew);
      Result.FKwargs := Part.FItems[2];
    end
    else
      Result := MakeInstance(FGraph, Func, AArgs, phCall);
    MakeObject(Result);
    Exit;
  end;
  Own := TPickleFunction(FindPointer(Functions,
    FullName(Func.FModule, Func.FText)));
  if Assigned(Own) then
  begin
    Result := Own(Self, AArgs);
    if Result = nil then
      Result := FGraph.None;
    Exit;
  end;
  Key := Func.FModule + '.' + Func.FText;
  if Key = '_codecs.encode' then
  begin
    NeedArgs(1, 3);
    if (AArgs.FCount > 1) and (AArgs.FItems[1].AsStr <> 'latin1') then
      Exit(FGraph.Bytes(Codecs.CodecEncodeText(First.AsStr,
        AArgs.FItems[1].AsStr)));
    Exit(FGraph.Bytes(PickleCodec.Latin1BytesOf(First.AsStr)));
  end;
  if (Key = 'builtins.bytes') or (Key = 'builtins.bytearray') then
  begin
    NeedArgs(0, 2);
    if AArgs.FCount = 2 then
      { bytearray('text', 'latin-1'), from Python 2 }
      Result := FGraph.ByteArray(Codecs.CodecEncodeText(First.AsStr,
        AArgs.FItems[1].AsStr))
    else if First = nil then
      Result := FGraph.ByteArray('')
    else if First.FKind in [poInt, poBool] then
    begin
      if First.AsInt < 0 then
        raise EPickleValueError.Create('negative count');
      Result := FGraph.ByteArray(StringOfChar(#0, First.AsInt));
    end
    else if First.FKind in [poList, poTuple] then
    begin
      Result := FGraph.ByteArray('');
      for N := 0 to First.FCount - 1 do
        Result.FText := Result.FText + ByteOf(First.FItems[N]);
    end
    else
      Result := FGraph.ByteArray(First.AsBytes);
    if Key = 'builtins.bytes' then
      Result := FGraph.Bytes(Result.FText);
    Exit;
  end;
  if (Key = 'builtins.set') or (Key = 'builtins.frozenset') then
  begin
    NeedArgs(0, 1);
    Result := FGraph.NewSet;
    if First <> nil then
    begin
      if not (First.FKind in [poList, poTuple, poSet, poFrozenSet]) then
        raise EPickleTypeError.Create('''' + First.TypeName +
          ''' object is not iterable');
      for N := 0 to First.FCount - 1 do
        AddItem(Result, First.FItems[N]);
    end;
    if Key = 'builtins.frozenset' then
      Result.FKind := poFrozenSet;
    Exit;
  end;
  if (Key = 'builtins.getattr') and (AArgs.FCount = 2) and
    (First.FKind = poGlobal) and (AArgs.FItems[1].FKind = poStr) then
    Exit(FGraph.Global(First.FModule, First.FText + '.' +
      AArgs.FItems[1].FText));
  if (Key = 'builtins.type') and (AArgs.FCount = 1) then
  begin
    if First.FKind = poNone then
      Exit(FGraph.Global('builtins', 'NoneType'));
    if (First.FKind = poGlobal) and (First.FText = 'Ellipsis') then
      Exit(FGraph.Global('builtins', 'ellipsis'));
    if (First.FKind = poGlobal) and (First.FText = 'NotImplemented') then
      Exit(FGraph.Global('builtins', 'NotImplementedType'));
    if First.FKind = poInstance then
      Exit(First.FCls);
    Exit(FGraph.Global('builtins', KindNames[First.FKind]));
  end;
  if Key = 'copyreg._reconstructor' then
    Exit(Reconstruct(AArgs));
  if (Key = 'copyreg.__newobj__') and (First <> nil) then
  begin
    Result := MakeInstance(FGraph, First, TupleOf(FGraph,
      Copy(AArgs.FItems, 0, AArgs.FCount), 1), phNew);
    MakeObject(Result);
    Exit;
  end;
  if (Key = 'datetime.timedelta') or (Key = 'datetime.timezone') or
    (Key = 'datetime.date') or (Key = 'datetime.time') or
    (Key = 'datetime.datetime') or (Key = 'zoneinfo.ZoneInfo._unpickle') then
  begin
    { a state of Python 2, read with the encoding latin1 }
    if (First <> nil) and (First.FKind = poStr) and
      (Func.FModule = 'datetime') and (Func.FText <> 'timezone') and
      (Func.FText <> 'timedelta') then
    begin
      AArgs := TupleOf(FGraph, Copy(AArgs.FItems, 0, AArgs.FCount));
      AArgs.FItems[0] := FGraph.Bytes(
        PickleCodec.Latin1BytesOf(First.FText));
    end;
    V := Pickle.PickleCallGlobal(Func.FModule, Func.FText, AArgs.ToValue);
    Result := MakeValue(FGraph, V);
    if Result.FZone <> nil then
      Result.FZone := AArgs.FItems[1];
    Exit;
  end;
  Result := Shared(FGraph, MakeInstance(FGraph, Func, AArgs, phCall));
  MakeObject(Result);
end;

procedure TUnpickler.DoReduce;
var
  AArgs, Func: TPickleObject;
begin
  AArgs := Pop;
  Func := Pop;
  Push(CallObject(Func, AArgs));
end;

procedure TUnpickler.DoNew(WithKwargs: Boolean);
var
  ACls, AArgs, AKwargs, O: TPickleObject;
  Op: string;
begin
  AKwargs := nil;
  Op := 'NEWOBJ';
  if WithKwargs then
  begin
    Op := 'NEWOBJ_EX';
    AKwargs := Pop;
  end;
  AArgs := Pop;
  ACls := Pop;
  if ACls.FKind <> poGlobal then
    raise EUnpicklingError.Create(Op +
      ' class argument must be a type, not ' + ACls.TypeName);
  if AArgs.FKind <> poTuple then
    raise EUnpicklingError.Create(Op +
      ' args argument must be a tuple, not ' + AArgs.TypeName);
  if WithKwargs and (AKwargs.FKind <> poDict) then
    raise EUnpicklingError.Create(Op +
      ' kwargs argument must be a dict, not ' + AKwargs.TypeName);
  O := MakeInstance(FGraph, ACls, AArgs, phNew);
  O.FKwargs := AKwargs;
  MakeObject(O);
  Push(O);
end;

procedure TUnpickler.DoBuild;
var
  O, AState, Slots: TPickleObject;
  Info: TPickleClassInfo;
  Usual: Boolean;
  N: Integer;

  procedure Merge(var Target: TPickleObject; Source: TPickleObject);
  var
    I: Integer;
    Key: TPickleObject;
  begin
    if Target = nil then
      Target := FGraph.Dict;
    for I := 0 to Source.FCount - 1 do
    begin
      Key := Source.FItems[I];
      { the names of attributes are interned }
      if Key.FKind = poStr then
        Key := FGraph.Intern(Key.FText);
      PutPair(Target, Key, Source.FValues[I]);
    end;
  end;

begin
  if FTop - 2 < Fence then
    Underflow;
  AState := Pop;
  O := FStack[FTop - 1];
  Info := nil;
  if (O.FKind = poInstance) and (O.FCls.FKind = poGlobal) then
    Info := FindPickleClass(O.FCls.FModule, O.FCls.FText);
  Slots := nil;
  Usual := AState.FKind in [poNone, poDict];
  if (AState.FKind = poTuple) and (AState.FCount = 2) and
    (AState.FItems[0].FKind in [poNone, poDict]) and
    (AState.FItems[1].FKind = poDict) then
    Usual := True;
  if (O.FKind = poInstance) and
    (not Usual or ((Info <> nil) and Info.OwnState)) then
  begin
    { a __setstate__ knows what this is }
    O.FState := AState;
    if (O.FObj <> nil) and Assigned(Info.OnSetState) then
      Info.OnSetState(O.FObj, AState);
    Exit;
  end;
  if (AState.FKind = poTuple) and (AState.FCount = 2) then
  begin
    Slots := AState.FItems[1];
    AState := AState.FItems[0];
  end;
  if AState.FKind <> poNone then
  begin
    if AState.FKind <> poDict then
      raise EUnpicklingError.Create('state is not a dictionary');
    if O.FKind = poGlobal then
    begin
      if AState.FCount > 0 then
        raise EPickleTypeError.Create('''mappingproxy'' object does not ' +
          'support item assignment');
    end
    else if O.FKind <> poInstance then
      NoAttribute(O, '__dict__')
    else
      Merge(O.FAttrs, AState);
  end;
  if Slots <> nil then
  begin
    if Slots.FKind <> poDict then
      raise EUnpicklingError.Create('slot state is not a dictionary');
    for N := 0 to Slots.FCount - 1 do
    begin
      if Slots.FItems[N].FKind <> poStr then
        raise EPickleTypeError.Create('attribute name must be string, ' +
          'not ''' + Slots.FItems[N].TypeName + '''');
      if O.FKind <> poInstance then
        NoAttribute(O, Slots.FItems[N].FText);
    end;
    if O.FKind = poInstance then
      Merge(O.FSlotAttrs, Slots);
  end;
  if (O.FObj = nil) or (O.FAttrs = nil) then
    Exit;
  if Assigned(Info.OnSetState) then
    Info.OnSetState(O.FObj, O.FAttrs)
  else
    SetPublished(O.FObj, O.FAttrs);
end;

{ ---- TUnpickler: the codes ---- }

{ one code; False at the end, with the result }
function TUnpickler.LoadNext(out Res: TPickleObject): Boolean;
var
  Op, N, EndPos: Integer;
  Line, Data: TByteArray;
  Parts: TPickleObjectArray;
  O, Other: TPickleObject;
  Text, AModule, AName: string;
  Number, Size: Int64;
  Count: UInt64;
  Big: TBigNum;
  TooLarge: Boolean;
  EndChar: Char;
  F: Double;
  Loader: function(Pid: TPickleObject): TPickleObject of object;

  { the length of a str or bytes }
  function ReadSize(Bytes: Integer; const What: string): Int64;
  var
    V: UInt64;
  begin
    V := ReadUInt(Bytes);
    if V > UInt64(High(Int64)) then
      raise PickleCodec.EPickleOverflowError.Create(What +
        ' exceeds system''s maximum size of 9223372036854775807 bytes');
    Result := V;
  end;

  { a line with something in it }
  function ReadFull: TByteArray;
  begin
    Result := ReadLine;
    if Length(Result) < 2 then
      raise EUnpicklingError.Create('pickle data was truncated');
  end;

begin
  Result := True;
  Res := nil;
  if not Fill(1) then
    raise EPickleEOFError.Create('Ran out of input');
  Op := ReadByte;
  case Op of
    { STOP }
    Ord('.'):
      begin
        Res := Pop;
        Exit(False);
      end;
    { MARK }
    Ord('('):
      begin
        SetLength(FMarks, Length(FMarks) + 1);
        FMarks[High(FMarks)] := FTop;
      end;
    { POP: an object, or the mark if nothing is above it }
    Ord('0'):
      if (Length(FMarks) > 0) and (FTop = Fence) then
        Marker
      else
        Pop;
    { POP_MARK }
    Ord('1'):
      Marker;
    { DUP }
    Ord('2'):
      begin
        if FTop <= Fence then
          Underflow;
        Push(FStack[FTop - 1]);
      end;
    { NONE, NEWTRUE and NEWFALSE }
    Ord('N'): Push(FGraph.None);
    $88: Push(FGraph.Bool(True));
    $89: Push(FGraph.Bool(False));
    { INT, a number as text }
    Ord('I'):
      begin
        Line := ReadFull;
        Text := PickleCodec.CStrOfBytes(Line);
        Number := PickleCodec.CStrtol(Text, EndPos, TooLarge);
        EndChar := #0;
        if EndPos <= Length(Text) then
          EndChar := Text[EndPos];
        { too large for C, or in a form that only Python knows }
        if TooLarge or not (EndChar in [#10, #0]) then
        begin
          try
            Big := PickleCodec.PyLongFromString(Text, 0);
          except
            on EPickleValueError do
              raise EPickleValueError.Create(
                'could not convert string to int');
          end;
          Push(FGraph.BigInt(Big));
        end
        { 00 and 01 stand for False and True }
        else if (Length(Line) = 3) and ((Number = 0) or (Number = 1)) then
          Push(FGraph.Bool(Number = 1))
        else
          Push(FGraph.Int(Number));
      end;
    { BININT, BININT1 and BININT2 }
    Ord('J'): Push(FGraph.Int(LongInt(UInt32(ReadUInt(4)))));
    Ord('K'): Push(FGraph.Int(ReadByte));
    Ord('M'): Push(FGraph.Int(ReadUInt(2)));
    { LONG, a number as text }
    Ord('L'):
      begin
        Line := ReadFull;
        { the L is not a part of the number }
        if Line[Length(Line) - 2] = Ord('L') then
          Line[Length(Line) - 2] := 0;
        Push(FGraph.BigInt(PickleCodec.PyLongFromString(
          PickleCodec.CStrOfBytes(Line), 0)));
      end;
    { LONG1 and LONG4 }
    $8A, $8B:
      begin
        if Op = $8A then
          N := ReadByte
        else
          N := LongInt(UInt32(ReadUInt(4)));
        if N < 0 then
          raise EUnpicklingError.Create(
            'LONG pickle has negative byte count');
        { no bytes stand for 0 }
        if N = 0 then
          Push(FGraph.Int(0))
        else
          Push(FGraph.BigInt(PickleCodec.DecodeLong(ReadRaw(N))));
      end;
    { FLOAT, a number as text }
    Ord('F'):
      begin
        Text := PickleCodec.CStrOfBytes(ReadFull);
        F := PickleCodec.PyOSStringToDouble(Text, EndPos);
        if (EndPos <= Length(Text)) and not (Text[EndPos] in [#10, #0]) then
          raise EPickleValueError.Create(
            'could not convert string to float');
        Push(FGraph.Float(F));
      end;
    { BINFLOAT, with the high byte first }
    Ord('G'):
      begin
        Data := ReadRaw(8);
        Count := 0;
        for N := 0 to 7 do
          Count := (Count shl 8) or Data[N];
        Push(FGraph.Float(PickleCodec.DoubleOfBits(Count)));
      end;
    { STRING, in quotes }
    Ord('S'):
      begin
        Line := ReadLine;
        Data := Copy(Line, 0, Length(Line) - 1);
        { the same quote on both sides }
        if (Length(Data) < 2) or (Data[0] <> Data[High(Data)]) or
          not (Data[0] in [Ord(''''), Ord('"')]) then
          raise EUnpicklingError.Create(
            'the STRING opcode argument must be quoted');
        Push(TextOf(PickleCodec.DecodeEscapeC(
          Copy(Data, 1, Length(Data) - 2))));
      end;
    { BINSTRING and SHORT_BINSTRING }
    Ord('T'):
      begin
        { a size without a sign, as the C version has it }
        Size := ReadUInt(4);
        Push(TextOf(ReadRaw(Size)));
      end;
    Ord('U'): Push(TextOf(ReadRaw(ReadByte)));
    { UNICODE, up to the end of the line }
    Ord('V'):
      begin
        Line := ReadLine;
        Push(FGraph.Str(PickleCodec.RawUnicodeEscapeDecodeC(
          Copy(Line, 0, Length(Line) - 1))));
      end;
    { BINUNICODE, SHORT_BINUNICODE and BINUNICODE8 }
    Ord('X'), $8C, $8D:
      begin
        case Op of
          Ord('X'): Size := ReadUInt(4);
          $8C: Size := ReadByte;
        else
          Size := ReadSize(8, 'BINUNICODE');
        end;
        Data := ReadRaw(Size);
        PickleCodec.CheckUtf8(Data, True);
        Push(FGraph.Str(PickleCodec.BytesToText(Data)));
      end;
    { BINBYTES, SHORT_BINBYTES, BINBYTES8 and BYTEARRAY8 }
    Ord('B'), Ord('C'), $8E, $96:
      begin
        case Op of
          Ord('B'): Size := ReadUInt(4);
          Ord('C'): Size := ReadByte;
          $8E: Size := ReadSize(8, 'BINBYTES');
        else
          Size := ReadSize(8, 'BYTEARRAY8');
        end;
        { even nothing can't be read at the end }
        if not Fill(1) then
          raise EUnpicklingError.Create('pickle data was truncated');
        Data := ReadRaw(Size);
        if Op = $96 then
          Push(FGraph.ByteArray(Data))
        else
          Push(FGraph.Bytes(Data));
      end;
    { NEXT_BUFFER }
    $97:
      begin
        if not FHasBuffers then
          raise EUnpicklingError.Create('pickle stream refers to ' +
            'out-of-band data but no *buffers* argument was given');
        if FNextBuffer > High(FBuffers) then
          raise EUnpicklingError.Create('not enough out-of-band buffers');
        Push(FBuffers[FNextBuffer]);
        Inc(FNextBuffer);
      end;
    { READONLY_BUFFER }
    $98:
      begin
        if FTop <= Fence then
          Underflow;
        O := FStack[FTop - 1];
        if not (O.FKind in [poBytes, poByteArray, poBuffer]) then
          raise EPickleTypeError.Create('memoryview: a bytes-like object ' +
            'is required, not ''' + O.TypeName + '''');
        if (O.FKind = poByteArray) or
          ((O.FKind = poBuffer) and not O.FReadOnly) then
          FStack[FTop - 1] := FGraph.Bytes(O.FText);
      end;
    { TUPLE: all above the mark }
    Ord('t'): Push(TupleOf(FGraph, Marker));
    { EMPTY_TUPLE, and TUPLE1 to TUPLE3 }
    Ord(')'): Push(FGraph.FEmptyTuple);
    $85, $86, $87:
      begin
        N := Op - $84;
        if FTop - Fence < N then
          Underflow;
        FTop := FTop - N;
        Push(TupleOf(FGraph, Copy(FStack, FTop, N)));
      end;
    { EMPTY_LIST, EMPTY_DICT and EMPTY_SET }
    Ord(']'): Push(FGraph.List);
    Ord('}'): Push(FGraph.Dict);
    $8F: Push(FGraph.NewSet);
    { LIST }
    Ord('l'):
      begin
        O := FGraph.List;
        O.FItems := Marker;
        O.FCount := Length(O.FItems);
        Push(O);
      end;
    { DICT }
    Ord('d'):
      begin
        Parts := Marker;
        if Odd(Length(Parts)) then
          raise EUnpicklingError.Create('odd number of items for DICT');
        O := FGraph.Dict;
        for N := 0 to Length(Parts) div 2 - 1 do
          PutPair(O, Parts[N * 2], Parts[N * 2 + 1]);
        Push(O);
      end;
    { FROZENSET }
    $91:
      begin
        Parts := Marker;
        O := FGraph.NewSet;
        for N := 0 to High(Parts) do
          AddItem(O, Parts[N]);
        O.FKind := poFrozenSet;
        Push(O);
      end;
    { APPEND }
    Ord('a'):
      begin
        if FTop - Fence < 2 then
          Underflow;
        SetLength(Parts, 1);
        Parts[0] := Pop;
        DoAppend(Parts);
      end;
    { APPENDS, SETITEMS and ADDITEMS }
    Ord('e'), Ord('u'), $90:
      begin
        Parts := Marker;
        if FTop <= Fence then
          Underflow;
        if Parts = nil then
          Exit;
        case Op of
          Ord('e'): DoAppend(Parts);
          $90: DoAddItems(Parts);
        else
          begin
            if Odd(Length(Parts)) then
              raise EUnpicklingError.Create(
                'odd number of items for SETITEMS');
            DoSetItems(Parts);
          end;
        end;
      end;
    { SETITEM }
    Ord('s'):
      begin
        if FTop - Fence < 3 then
          Underflow;
        SetLength(Parts, 2);
        { the value is on top, the key below }
        Parts[1] := Pop;
        Parts[0] := Pop;
        DoSetItems(Parts);
      end;
    { GET and PUT, with the number as text }
    Ord('g'), Ord('p'):
      begin
        Line := ReadFull;
        if (Op = Ord('p')) and (FTop <= Fence) then
          Underflow;
        Big := PickleCodec.PyLongFromString(
          PickleCodec.CStrOfBytes(Line), 10);
        if not BigNum.BigTryToInt64(Big, Number) then
          raise PickleCodec.EPickleOverflowError.Create(
            'Python int too large to convert to C ssize_t');
        if Op = Ord('g') then
          Push(MemoGet(Number))
        else
        begin
          if Number < 0 then
            raise EPickleValueError.Create('negative PUT argument');
          PutTop(Number);
        end;
      end;
    { BINGET and LONG_BINGET, BINPUT and LONG_BINPUT, MEMOIZE }
    Ord('h'): Push(MemoGet(ReadByte));
    Ord('j'): Push(MemoGet(ReadUInt(4)));
    Ord('q'): PutTop(ReadByte);
    Ord('r'): PutTop(ReadUInt(4));
    $94: PutTop(FMemoCount);
    Ord('R'): DoReduce;
    Ord('b'): DoBuild;
    { NEWOBJ and NEWOBJ_EX }
    $81: DoNew(False);
    $92: DoNew(True);
    { GLOBAL: two lines }
    Ord('c'):
      begin
        AModule := ReadName(False);
        AName := ReadName(False);
        Push(FindGlobal(Self, AModule, AName));
      end;
    { STACK_GLOBAL: the name is on top, the module below }
    $93:
      begin
        O := Pop;
        Other := Pop;
        if (O.FKind <> poStr) or (Other.FKind <> poStr) then
          raise EUnpicklingError.Create('STACK_GLOBAL requires str');
        Push(FindGlobal(Self, Other.FText, O.FText));
      end;
    { OBJ }
    Ord('o'):
      begin
        Parts := Marker;
        if Parts = nil then
          Underflow;
        Push(Instantiate(Parts[0], TupleOf(FGraph, Parts, 1)));
      end;
    { INST }
    Ord('i'):
      begin
        { the mark is looked for first }
        Parts := Marker;
        AModule := ReadName(True);
        AName := ReadName(True);
        Push(Instantiate(FindGlobal(Self, AModule, AName),
          TupleOf(FGraph, Parts)));
      end;
    { EXT1, EXT2 and EXT4 }
    $82, $83, $84:
      begin
        case Op of
          $82: Number := ReadByte;
          $83: Number := ReadUInt(2);
        else
          Number := LongInt(UInt32(ReadUInt(4)));
        end;
        if Number <= 0 then
          raise EUnpicklingError.Create('EXT specifies code <= 0');
        if not Assigned(PickleExtensionName) or
          not PickleExtensionName(Number, AModule, AName) then
          raise EPickleValueError.Create(Format(
            'unregistered extension code %d', [Number]));
        Push(FindGlobal(Self, AModule, AName));
      end;
    { PROTO }
    $80:
      begin
        N := ReadByte;
        if N > HIGHEST_PROTOCOL then
          raise EPickleValueError.Create(Format(
            'unsupported pickle protocol: %d', [N]));
        FProto := N;
      end;
    { FRAME: all of it must be there }
    $95:
      begin
        Count := ReadUInt(8);
        if Count > UInt64(High(Int64)) then
          raise PickleCodec.EPickleOverflowError.Create('FRAME length ' +
            'exceeds system''s maximum of 9223372036854775807 bytes');
        if Count > UInt64(High(Int64) - FPos) then
          raise EUnpicklingError.Create(
            'read would overflow (invalid bytecode)');
        if not Fill(Count) then
          raise EUnpicklingError.Create('pickle data was truncated');
      end;
    { PERSID and BINPERSID }
    Ord('P'), Ord('Q'):
      begin
        Loader := @PersistentLoad;
        { this raises the error }
        if TMethod(Loader).Code = Pointer(@TUnpickler.PersistentLoad) then
          PersistentLoad(nil);
        if Op = Ord('Q') then
          O := Pop
        else
        begin
          Line := ReadLine;
          Text := PickleCodec.BytesToText(Copy(Line, 0, Length(Line) - 1));
          if not IsAscii(Text) then
            raise EUnpicklingError.Create(
              'persistent IDs in protocol 0 must be ASCII strings');
          O := FGraph.Str(Text);
        end;
        O := PersistentLoad(O);
        if O = nil then
          O := FGraph.None;
        Push(O);
      end;
  else
    { show the character if it can be shown }
    if (Op >= $20) and (Op <= $7E) and (Op <> Ord('''')) and
      (Op <> Ord('\')) then
      raise EUnpicklingError.Create('invalid load key, ''' + Chr(Op) +
        '''.')
    else
      raise EUnpicklingError.Create('invalid load key, ''\x' +
        PickleCodec.HexLower(Op, 2) + '''.');
  end;
end;

function TUnpickler.Load: TPickleObject;
var
  N: Integer;
  Done: Boolean;
begin
  FTop := 0;
  FMarks := nil;
  FProto := 0;
  FMade.Clear;
  Done := False;
  try
    while LoadNext(Result) do
      ;
    Done := True;
  finally
    { nobody else knows the objects that were made before an error }
    if not Done then
      for N := 0 to FMade.Count - 1 do
      begin
        FGraph.FWrapped.Delete(FGraph.FWrapped.IndexOf(
          PointerText(FMade[N])));
        TObject(FMade[N]).Free;
      end;
    { what was read too much belongs to the next one }
    if FSeekable and (FLen > FPos) then
    begin
      FStream.Seek(FPos - FLen, soCurrent);
      FLen := FPos;
    end;
  end;
end;
