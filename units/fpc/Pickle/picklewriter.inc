{ The class Pickler of Modules/_pickle.c. A part of PickleObjects. }

{ ---- TPickler: the stream ---- }

constructor TPickler.Create(AGraph: TPickleGraph; AStream: TStream;
  Protocol: Integer; AFixImports: Boolean;
  ABufferCallback: TPickleBufferCallback);
begin
  inherited Create;
  { a negative number asks for the highest protocol }
  if Protocol < 0 then
    Protocol := HIGHEST_PROTOCOL;
  if Protocol > HIGHEST_PROTOCOL then
    raise EPickleValueError.Create(Format(
      'pickle protocol must be <= %d', [HIGHEST_PROTOCOL]));
  if Assigned(ABufferCallback) and (Protocol < 5) then
    raise EPickleValueError.Create('buffer_callback needs protocol >= 5');
  FGraph := AGraph;
  FStream := AStream;
  FProto := Protocol;
  { protocol 0 is made of text, all others of bytes }
  FBin := Protocol > 0;
  FFixImports := AFixImports and (Protocol < 3);
  FBufferCallback := ABufferCallback;
  FMemo := TPickleMemo.Create;
  FTemp := TPickleGraph.Create;
  FFastMemo := TFPList.Create;
end;

destructor TPickler.Destroy;
begin
  { only there if something went wrong }
  FFrame.Free;
  FDispatch.Free;
  FFastMemo.Free;
  FMemo.Free;
  FTemp.Free;
  inherited Destroy;
end;

procedure TPickler.ClearMemo;
begin
  FMemo.Clear;
  { nothing knows these objects any more }
  FTemp.Free;
  FTemp := TPickleGraph.Create;
end;

procedure WriteString(S: TStream; const Data: string);
begin
  if Data <> '' then
    S.WriteBuffer(Data[1], Length(Data));
end;

procedure TPickler.WriteText(const S: string);
begin
  { with protocol 4 all goes through the current frame }
  if FFrame <> nil then
    WriteString(FFrame, S)
  else
    WriteString(FStream, S);
end;

procedure TPickler.Write(const Data: TByteArray);
begin
  WriteText(PickleCodec.BytesToText(Data));
end;

procedure TPickler.WriteOp(Op: Byte);
begin
  WriteText(Chr(Op));
end;

procedure TPickler.CommitFrame(Force: Boolean);
var
  Header: TByteArray;
begin
  if (FFrame = nil) or (not Force and (FFrame.Size < FRAME_SIZE_TARGET)) then
    Exit;
  { a very short frame would not pay for its head }
  if FFrame.Size >= 4 then
  begin
    Header := nil;
    { FRAME }
    PickleCodec.AppendByte(Header, $95);
    PickleCodec.AppendU64LE(Header, UInt64(FFrame.Size));
    FStream.WriteBuffer(Header[0], Length(Header));
  end;
  if FFrame.Size > 0 then
    FStream.WriteBuffer(FFrame.Memory^, FFrame.Size);
  FFrame.Clear;
end;

{ _Pickler_write_bytes }
procedure TPickler.WriteLarge(const Header: TByteArray;
  const Payload: string);
begin
  if (FFrame = nil) or (Length(Payload) < FRAME_SIZE_TARGET) then
  begin
    Write(Header);
    WriteText(Payload);
    Exit;
  end;
  { a frame ends first, as large data stands outside of frames }
  CommitFrame(True);
  FStream.WriteBuffer(Header[0], Length(Header));
  WriteString(FStream, Payload);
end;

procedure TPickler.Dump(O: TPickleObject);
begin
  if FProto >= 2 then
  begin
    { PROTO }
    WriteOp($80);
    WriteOp(FProto);
  end;
  if FProto >= 4 then
    FFrame := TMemoryStream.Create;
  FDepth := 0;
  FFastNesting := 0;
  FFastMemo.Clear;
  try
    Save(O);
    { STOP }
    WriteOp(Ord('.'));
    CommitFrame(True);
  finally
    FreeAndNil(FFrame);
  end;
end;

{ ---- TPickler: the memo ---- }

procedure TPickler.MemoPut(O: TPickleObject);
var
  Number: Integer;
  Data: TByteArray;
begin
  if FFast then
    Exit;
  Number := FMemo.Count;
  FMemo.Put(O, Number);
  Data := nil;
  if FProto >= 4 then
    { MEMOIZE counts by itself, so it needs no number }
    WriteOp($94)
  else if not FBin then
    WriteText('p' + IntToStr(Number) + #10)
  else
  begin
    if Number < 256 then
    begin
      { BINPUT }
      PickleCodec.AppendByte(Data, Ord('q'));
      PickleCodec.AppendByte(Data, Number);
    end
    else
    begin
      { LONG_BINPUT }
      PickleCodec.AppendByte(Data, Ord('r'));
      PickleCodec.AppendU32LE(Data, UInt32(Number));
    end;
    Write(Data);
  end;
end;

procedure TPickler.MemoGet(Number: Int64);
var
  Data: TByteArray;
begin
  Data := nil;
  if not FBin then
    WriteText('g' + IntToStr(Number) + #10)
  else
  begin
    if Number < 256 then
    begin
      { BINGET }
      PickleCodec.AppendByte(Data, Ord('h'));
      PickleCodec.AppendByte(Data, Number);
    end
    else
    begin
      { LONG_BINGET }
      PickleCodec.AppendByte(Data, Ord('j'));
      PickleCodec.AppendU32LE(Data, UInt32(Number));
    end;
    Write(Data);
  end;
end;

procedure TPickler.FastEnter(O: TPickleObject);
begin
  if not FFast then
    Exit;
  Inc(FFastNesting);
  { only deep structures are looked at, because most are not circular }
  if FFastNesting < FAST_NESTING_LIMIT then
    Exit;
  if FFastMemo.IndexOf(O) >= 0 then
    raise EPickleValueError.Create('fast mode: can''t pickle cyclic ' +
      'objects including object type ' + O.TypeName + ' at 0x' +
      LowerCase(PointerText(O)));
  FFastMemo.Add(O);
end;

procedure TPickler.FastLeave(O: TPickleObject);
begin
  if not FFast then
    Exit;
  if FFastNesting >= FAST_NESTING_LIMIT then
    FFastMemo.Remove(O);
  Dec(FFastNesting);
end;

{ ---- TPickler: simple values ---- }

procedure TPickler.SaveInt(const V: TBigNum);
var
  Small: Int64;
  Enc, Data: TByteArray;
  Fits: Boolean;
begin
  Fits := BigNum.BigTryToInt64(V, Small) and (Small >= Low(LongInt)) and
    (Small <= High(LongInt));
  Data := nil;
  if Fits and FBin then
  begin
    { BININT1, BININT2 or BININT }
    if (Small >= 0) and (Small <= $FF) then
    begin
      PickleCodec.AppendByte(Data, Ord('K'));
      PickleCodec.AppendByte(Data, Small);
    end
    else if (Small >= 0) and (Small <= $FFFF) then
    begin
      PickleCodec.AppendByte(Data, Ord('M'));
      PickleCodec.AppendU16LE(Data, UInt32(Small));
    end
    else
    begin
      PickleCodec.AppendByte(Data, Ord('J'));
      PickleCodec.AppendI32LE(Data, LongInt(Small));
    end;
    Write(Data);
  end
  else if Fits then
    WriteText('I' + IntToStr(Small) + #10)
  else if FProto >= 2 then
  begin
    Enc := PickleCodec.EncodeLong(V);
    { LONG1 up to 255 bytes, or else LONG4 }
    if Length(Enc) < 256 then
    begin
      PickleCodec.AppendByte(Data, $8A);
      PickleCodec.AppendByte(Data, Length(Enc));
    end
    else
    begin
      PickleCodec.AppendByte(Data, $8B);
      PickleCodec.AppendI32LE(Data, Length(Enc));
    end;
    Write(Data);
    Write(Enc);
  end
  else
    { the L at the end marks a long, as in Python 2 }
    WriteText('L' + BigNum.BigToString(V) + 'L' + #10);
end;

procedure TPickler.SaveFloat(V: Double);
var
  Bits: UInt64;
  Data: TByteArray;
  N: Integer;
begin
  if not FBin then
  begin
    WriteText('F' + Json.PythonFloatRepr(V) + #10);
    Exit;
  end;
  Bits := PickleCodec.FloatBitsOf(V);
  Data := nil;
  { BINFLOAT, with the high byte first }
  PickleCodec.AppendByte(Data, Ord('G'));
  for N := 7 downto 0 do
    PickleCodec.AppendByte(Data, Byte(Bits shr (N * 8)));
  Write(Data);
end;

{ the code of a str or bytes, with its length }
function LengthHeader(ShortOp, LongOp, LargeOp: Byte; Size: Int64):
  TByteArray;
begin
  Result := nil;
  if (ShortOp <> 0) and (Size <= $FF) then
  begin
    PickleCodec.AppendByte(Result, ShortOp);
    PickleCodec.AppendByte(Result, Size);
  end
  else if Size <= $FFFFFFFF then
  begin
    PickleCodec.AppendByte(Result, LongOp);
    PickleCodec.AppendU32LE(Result, UInt32(Size));
  end
  else
  begin
    PickleCodec.AppendByte(Result, LargeOp);
    PickleCodec.AppendU64LE(Result, UInt64(Size));
  end;
end;

procedure TPickler.SaveStr(O: TPickleObject);
var
  ShortOp: Byte;
begin
  if FBin then
  begin
    ShortOp := 0;
    { SHORT_BINUNICODE }
    if FProto >= 4 then
      ShortOp := $8C;
    WriteLarge(LengthHeader(ShortOp, Ord('X'), $8D, Length(O.FText)),
      O.FText);
  end
  else
    WriteText('V' + PickleCodec.Proto0EscapeStr(O.FText) + #10);
  MemoPut(O);
end;

{ _save_bytes_data }
procedure TPickler.SaveBytesData(O: TPickleObject);
begin
  WriteLarge(LengthHeader(Ord('C'), Ord('B'), $8E, Length(O.FText)),
    O.FText);
  MemoPut(O);
end;

{ _save_bytearray_data }
procedure TPickler.SaveByteArrayData(O: TPickleObject);
var
  Header: TByteArray;
begin
  Header := nil;
  { BYTEARRAY8 }
  PickleCodec.AppendByte(Header, $96);
  PickleCodec.AppendU64LE(Header, UInt64(Length(O.FText)));
  WriteLarge(Header, O.FText);
  MemoPut(O);
end;

{ a str or bytes that is a new object, unless Python has only one of it }
function TPickler.NewStr(const S: string): TPickleObject;
begin
  if (S = '') or (LatinChar(S) >= 0) then
    Result := FGraph.Str(S)
  else
    Result := FTemp.Str(S);
end;

function TPickler.NewBytes(const S: string): TPickleObject;
begin
  if Length(S) <= 1 then
    Result := FGraph.Bytes(S)
  else
    Result := FTemp.Bytes(S);
end;

procedure TPickler.SaveCall(Func: TPickleObject;
  const AArgs: array of TPickleArg; O: TPickleObject);
var
  R: TPickleReduce;
begin
  R := NoReduce;
  R.Func := Func;
  R.Args := FTemp.Tuple(AArgs);
  SaveReduce(R, O);
end;

procedure TPickler.SaveBytes(O: TPickleObject);
begin
  if FProto >= 3 then
    SaveBytesData(O)
  { no code for bytes yet: write a call that makes them }
  else if O.FText = '' then
    SaveCall(FGraph.Global('builtins', 'bytes'), [], O)
  else
    SaveCall(FGraph.Global('_codecs', 'encode'),
      [NewStr(PickleCodec.Latin1StringOf(O.AsBytes)),
      FGraph.Intern('latin1')], O);
end;

procedure TPickler.SaveByteArray(O: TPickleObject);
begin
  if FProto >= 5 then
    SaveByteArrayData(O)
  else if O.FText = '' then
    SaveCall(FGraph.Global('builtins', 'bytearray'), [], O)
  else
    SaveCall(FGraph.Global('builtins', 'bytearray'),
      [NewBytes(O.FText)], O);
end;

procedure TPickler.SaveBuffer(O: TPickleObject);
var
  InBand: Boolean;
begin
  if FProto < 5 then
    raise EPicklingError.Create(
      'PickleBuffer can only be pickled with protocol >= 5');
  InBand := True;
  if Assigned(FBufferCallback) then
    InBand := FBufferCallback(O);
  if InBand then
  begin
    if O.FReadOnly then
      SaveBytesData(O)
    else
      SaveByteArrayData(O);
    Exit;
  end;
  { NEXT_BUFFER }
  WriteOp($97);
  if O.FReadOnly then
    { READONLY_BUFFER }
    WriteOp($98);
end;

{ ---- TPickler: containers ---- }

procedure TPickler.SaveTuple(O: TPickleObject);
var
  N: Integer;
  Number: Int64;
  Short: Boolean;
begin
  if O.FCount = 0 then
  begin
    { the empty tuple is not remembered }
    if FBin then
      WriteText(')')
    else
      WriteText('(t');
    Exit;
  end;
  { these have codes of their own, without a mark }
  Short := (O.FCount <= 3) and (FProto >= 2);
  if not Short then
    WriteText('(');
  for N := 0 to O.FCount - 1 do
    Save(O.FItems[N]);
  { It was not in the memo before. If it is now, it holds itself: throw
    its items away and take the one from the memo. }
  if FMemo.Find(O, Number) then
  begin
    if Short or not FBin then
    begin
      for N := 1 to O.FCount do
        WriteText('0');
      { and the mark }
      if not Short then
        WriteText('0');
    end
    else
      { POP_MARK }
      WriteText('1');
    MemoGet(Number);
    Exit;
  end;
  if Short then
    WriteOp($84 + O.FCount)
  else
    WriteText('t');
  MemoPut(O);
end;

procedure TPickler.BatchList(O: TPickleObject; Exact: Boolean);
var
  N, Last: Integer;
begin
  if not FBin or (O.FCount = 1) then
  begin
    { one at a time }
    N := 0;
    while N < O.FCount do
    begin
      Save(O.FItems[N]);
      WriteText('a');
      Inc(N);
    end;
    Exit;
  end;
  N := 0;
  while N < O.FCount do
  begin
    { batch_list, which reads from an iterator, takes the last single
      item alone; batch_list_exact doesn't }
    if not Exact and (N = O.FCount - 1) then
    begin
      Save(O.FItems[N]);
      WriteText('a');
      Exit;
    end;
    Last := N + BATCHSIZE;
    WriteText('(');
    { the list can become shorter while it is written }
    while (N < Last) and (N < O.FCount) do
    begin
      Save(O.FItems[N]);
      Inc(N);
    end;
    { APPENDS }
    WriteText('e');
  end;
end;

procedure TPickler.BatchDict(O: TPickleObject; Exact: Boolean);
var
  N, Start: Integer;

  procedure SavePair;
  begin
    Save(O.FItems[N]);
    Save(O.FValues[N]);
    Inc(N);
  end;

begin
  N := 0;
  if not FBin or (O.FCount = 1) then
  begin
    while N < O.FCount do
    begin
      SavePair;
      { SETITEM }
      WriteText('s');
    end;
    Exit;
  end;
  if O.FCount = 0 then
    Exit;
  repeat
    Start := N;
    if not Exact then
    begin
      if N >= O.FCount then
        Exit;
      if N = O.FCount - 1 then
      begin
        SavePair;
        WriteText('s');
        Exit;
      end;
    end;
    WriteText('(');
    while (N < Start + BATCHSIZE) and (N < O.FCount) do
      SavePair;
    { SETITEMS }
    WriteText('u');
  { with a full last batch, batch_dict_exact writes an empty one more }
  until N - Start < BATCHSIZE;
end;

procedure TPickler.SaveList(O: TPickleObject);
begin
  FastEnter(O);
  if FBin then
    WriteText(']')
  else
    WriteText('(l');
  { before the items, which can hold the list itself }
  MemoPut(O);
  BatchList(O, True);
  FastLeave(O);
end;

procedure TPickler.SaveDict(O: TPickleObject);
begin
  FastEnter(O);
  if FBin then
    WriteText('}')
  else
    WriteText('(d');
  MemoPut(O);
  BatchDict(O, True);
  FastLeave(O);
end;

function ItemsAsList(G: TPickleGraph; O: TPickleObject): TPickleObject;
begin
  Result := G.List;
  Result.FItems := Copy(O.FItems, 0, O.FCount);
  Result.FCount := O.FCount;
end;

function CopyDict(G: TPickleGraph; O: TPickleObject): TPickleObject;
begin
  Result := G.Dict;
  Result.FItems := Copy(O.FItems, 0, O.FCount);
  Result.FValues := Copy(O.FValues, 0, O.FCount);
  Result.FCount := O.FCount;
  Result.Rehash(Length(O.FSlots));
end;

procedure TPickler.SaveSet(O: TPickleObject);
var
  N, Start: Integer;
begin
  if FProto < 4 then
  begin
    { no code for sets yet: write a call with a list }
    SaveCall(FGraph.Global('builtins', 'set'), [ItemsAsList(FTemp, O)], O);
    Exit;
  end;
  { EMPTY_SET }
  WriteOp($8F);
  MemoPut(O);
  if O.FCount = 0 then
    Exit;
  N := 0;
  repeat
    Start := N;
    WriteText('(');
    while (N < Start + BATCHSIZE) and (N < O.FCount) do
    begin
      Save(O.FItems[N]);
      Inc(N);
    end;
    { ADDITEMS }
    WriteOp($90);
  until N - Start < BATCHSIZE;
end;

procedure TPickler.SaveFrozenSet(O: TPickleObject);
var
  N: Integer;
  Number: Int64;
begin
  FastEnter(O);
  if FProto < 4 then
  begin
    SaveCall(FGraph.Global('builtins', 'frozenset'),
      [ItemsAsList(FTemp, O)], O);
    Exit;
  end;
  { a frozenset can't grow, so all its items come first }
  WriteText('(');
  for N := 0 to O.FCount - 1 do
    Save(O.FItems[N]);
  { as in SaveTuple: it holds itself }
  if FMemo.Find(O, Number) then
  begin
    WriteText('1');
    MemoGet(Number);
    Exit;
  end;
  { FROZENSET }
  WriteOp($91);
  MemoPut(O);
end;

{ ---- TPickler: globals ---- }

function SplitName(const Name: string): TStringArray;
var
  At: Integer;
  Rest: string;
begin
  Result := nil;
  Rest := Name;
  repeat
    At := Pos('.', Rest);
    SetLength(Result, Length(Result) + 1);
    if At = 0 then
      Result[High(Result)] := Rest
    else
      Result[High(Result)] := Copy(Rest, 1, At - 1);
    System.Delete(Rest, 1, At);
  until At = 0;
end;

procedure RenameFor2(var AModule, AName: string);
var
  N: Integer;
begin
  for N := 0 to High(NamesTo2) do
    if (NamesTo2[N, 0] = AModule) and (NamesTo2[N, 1] = AName) then
    begin
      AModule := NamesTo2[N, 2];
      AName := NamesTo2[N, 3];
      Exit;
    end;
  for N := 0 to High(ModulesTo2) do
    if ModulesTo2[N, 0] = AModule then
    begin
      AModule := ModulesTo2[N, 1];
      Exit;
    end;
end;

function IsAscii(const S: string): Boolean;
var
  C: Char;
begin
  for C in S do
    if C >= #$80 then
      Exit(False);
  Result := True;
end;

procedure TPickler.SaveGlobal(O: TPickleObject; const AName: string);
var
  ModName, Name: string;
  Path: TStringArray;
  Code: Int64;
  Data: TByteArray;
  N: Integer;
begin
  Name := AName;
  if Name = '' then
    Name := O.FText;
  ModName := O.FModule;
  if O.FKind = poInstance then
    ModName := O.FCls.FModule
  else if O.FKind <> poGlobal then
    ModName := 'builtins';
  if FProto >= 2 then
  begin
    Code := 0;
    if Assigned(PickleExtensionCode) then
      Code := PickleExtensionCode(ModName, Name);
    if Code <> 0 then
    begin
      Data := nil;
      { EXT1, EXT2 or EXT4 }
      if Code <= $FF then
      begin
        PickleCodec.AppendByte(Data, $82);
        PickleCodec.AppendByte(Data, Code);
      end
      else if Code <= $FFFF then
      begin
        PickleCodec.AppendByte(Data, $83);
        PickleCodec.AppendU16LE(Data, UInt32(Code));
      end
      else
      begin
        PickleCodec.AppendByte(Data, $84);
        PickleCodec.AppendU32LE(Data, UInt32(Code));
      end;
      Write(Data);
      { it is not in the memo, as the code is short }
      Exit;
    end;
  end;
  if FProto >= 4 then
  begin
    { the name of its module is a str of this type alone }
    if (ModName = 'array') and (Name = 'array') then
      Save(NewStr(ModName))
    else
      Save(FGraph.Intern(ModName));
    if MadeInC(ModName, Name) then
      Save(NewStr(Name))
    else
      Save(FGraph.Intern(Name));
    { STACK_GLOBAL }
    WriteOp($93);
    MemoPut(O);
    Exit;
  end;
  { Outer.Inner is getattr(Outer, 'Inner') in the old protocols }
  Path := SplitName(Name);
  for N := 1 to High(Path) do
  begin
    Save(FGraph.Global('builtins', 'getattr'));
    if FProto < 2 then
      WriteText('(');
  end;
  Name := Path[0];
  { GLOBAL }
  WriteText('c');
  if FFixImports then
    RenameFor2(ModName, Name);
  if (FProto < 3) and not IsAscii(ModName) then
    raise EPicklingError.Create(Format('can''t pickle module identifier ' +
      '''%s'' using pickle protocol %d', [ModName, FProto]));
  WriteText(ModName + #10);
  if (FProto < 3) and not IsAscii(Name) then
    raise EPicklingError.Create(Format('can''t pickle global identifier ' +
      '''%s'' using pickle protocol %d', [Name, FProto]));
  WriteText(Name + #10);
  for N := 1 to High(Path) do
  begin
    Save(NewStr(Path[N]));
    { TUPLE or TUPLE2, and REDUCE }
    if FProto < 2 then
      WriteText('t')
    else
      WriteOp($86);
    WriteText('R');
  end;
  MemoPut(O);
end;

{ ---- TPickler: objects of classes ---- }

function TPickler.PersistentId(O: TPickleObject): TPickleObject;
begin
  Result := nil;
  if O = nil then ;
end;

function TPickler.ReducerOverride(O: TPickleObject; out R: TPickleReduce):
  Boolean;
begin
  R := NoReduce;
  Result := False;
  if O = nil then ;
end;

function StrOf(O: TPickleObject): string;
begin
  { str() of what programs use as an id }
  case O.FKind of
    poInt: Result := BigNum.BigToString(O.FNumber);
    poNone: Result := 'None';
    poBool:
      if O.AsBool then
        Result := 'True'
      else
        Result := 'False';
    poFloat: Result := Json.PythonFloatRepr(O.FFloat);
  else
    Result := O.AsStr;
  end;
end;

function TPickler.SavePersistent(O: TPickleObject): Boolean;
var
  Pid: TPickleObject;
  T: string;
begin
  Pid := PersistentId(O);
  Result := (Pid <> nil) and (Pid.FKind <> poNone);
  if not Result then
    Exit;
  if FBin then
  begin
    Save(Pid, True);
    { BINPERSID }
    WriteText('Q');
    Exit;
  end;
  T := StrOf(Pid);
  if not IsAscii(T) then
    raise EPicklingError.Create(
      'persistent IDs in protocol 0 must be ASCII strings');
  WriteText('P' + T + #10);
end;

procedure TPickler.RegisterReducer(const AModule, AName: string;
  Func: TPickleReducer);
begin
  if FDispatch = nil then
    FDispatch := NewTable;
  PutPointer(FDispatch, FullName(AModule, AName), Pointer(Func));
end;

{ the function for the class of an object in the dispatch table }
function TPickler.FindReducer(O: TPickleObject): TPickleReducer;
var
  Table: TStringList;
  Key: string;
begin
  Table := Reducers;
  if FDispatch <> nil then
    Table := FDispatch;
  Result := nil;
  if Table.Count = 0 then
    Exit;
  if O.FKind = poInstance then
  begin
    if O.FCls.FKind <> poGlobal then
      Exit;
    Key := FullName(O.FCls.FModule, O.FCls.FText);
  end
  else
    Key := FullName('datetime', O.TypeName);
  if O.TypeName = 'zoneinfo.ZoneInfo' then
    Key := FullName('zoneinfo', 'ZoneInfo');
  Result := TPickleReducer(FindPointer(Table, Key));
end;

{ the built-in class that an object is made of: what PickleClass says, or
  a guess }
function BaseOf(O: TPickleObject; Info: TPickleClassInfo): TPickleKind;
begin
  if Info <> nil then
    Exit(Info.Base);
  if O.FListItems then
    Exit(poList);
  if O.FDictItems then
    Exit(poDict);
  Result := poInstance;
  if O.FArgs.FCount = 0 then
    Exit;
  { __getnewargs__ of the subclasses of these gives one argument }
  Result := poTuple;
  if (O.FArgs.FCount = 1) and
    (O.FArgs.FItems[0].FKind in [poInt, poFloat, poStr, poBytes]) then
    Result := O.FArgs.FItems[0].FKind;
end;

{ base(obj): a new object of the built-in class }
function BaseValue(P: TPickler; O: TPickleObject; Base: TPickleKind;
  Info: TPickleClassInfo): TPickleObject;
var
  T, First: TPickleObject;
begin
  T := O.FArgs;
  First := nil;
  if T.FCount = 1 then
    First := T.FItems[0];
  case Base of
    poInstance: Result := P.FGraph.None;
    poList: Result := ItemsAsList(P.FTemp, O);
    poDict:
      begin
        Result := CopyDict(P.FTemp, O);
      end;
    poTuple:
      begin
        { a namedtuple has its items as arguments, a plain subclass one
          tuple }
        if (First <> nil) and (First.FKind = poTuple) and
          ((Info = nil) or not Info.NamedTuple) then
          T := First;
        Result := TupleOf(P.FTemp, Copy(T.FItems, 0, T.FCount));
      end;
  else
    begin
      if First = nil then
        raise EPicklingError.Create('the class ' + O.FCls.FText +
          ' needs its value as an argument');
      case First.FKind of
        poStr: Result := P.NewStr(First.FText);
        poBytes: Result := P.NewBytes(First.FText);
      else
        Result := First;
      end;
    end;
  end;
end;

function DateClass(Kind: Pickle.TPickleKind): string;
begin
  case Kind of
    pkDate: Result := 'date';
    pkTime: Result := 'time';
  else
    Result := 'datetime';
  end;
end;

function TPickler.ReduceEx(O: TPickleObject): TPickleReduce;
var
  Info: TPickleClassInfo;
  State, Zone: TPickleObject;
  Base: TPickleKind;
  V: Pickle.TPickleValue;
  N: Integer;
  List: TPickleObjectArray;
begin
  Result := NoReduce;
  if O.FKind = poValue then
  begin
    V := O.FValue;
    case V.Kind of
      pkTimedelta:
        begin
          Result.Func := FGraph.Global('datetime', 'timedelta');
          Result.Args := FTemp.Tuple([V.TDDays, V.TDSeconds, V.TDMicros]);
        end;
      pkTZOffset:
        if V.DTZoneKind in [pzZoneInfo, pzZoneInfoNoCache] then
        begin
          { ZoneInfo.__reduce__ gives the method _unpickle, which itself is
            written as getattr(ZoneInfo, ...) in every protocol }
          Result.Func := MakeInstance(FTemp,
            FGraph.Global('builtins', 'getattr'),
            FTemp.Tuple([FGraph.Global('zoneinfo', 'ZoneInfo'),
            NewStr('_unpickle')]), phCall);
          Result.Args := FTemp.Tuple([FGraph.Intern(V.DTZoneName),
            Ord(V.DTZoneKind = pzZoneInfo)]);
        end
        else
        begin
          Result.Func := FGraph.Global('datetime', 'timezone');
          State := MakeValue(FTemp, Pickle.PickleTimedelta(0, 0,
            V.DTOffsetMicros));
          if V.DTZoneKind = pzNamed then
            Result.Args := FTemp.Tuple([State,
              FGraph.Intern(V.DTZoneName)])
          else
            Result.Args := FTemp.Tuple([State]);
        end;
    else
      begin
        Result.Func := FGraph.Global('datetime', DateClass(V.Kind));
        State := NewBytes(PickleCodec.BytesToText(
          Pickle.PickleDateTimeState(V, FProto)));
        Zone := O.FZone;
        if Zone <> nil then
          Result.Args := FTemp.Tuple([State, Zone])
        else
          Result.Args := FTemp.Tuple([State]);
      end;
    end;
    Exit;
  end;
  if O.FKind <> poInstance then
    raise EPicklingError.Create('can''t pickle ''' + O.TypeName +
      ''' object');
  Info := nil;
  if O.FCls.FKind = poGlobal then
    Info := FindPickleClass(O.FCls.FModule, O.FCls.FText);
  { the attributes of a Pascal object, as they are now }
  if O.FObj <> nil then
  begin
    O.FAttrs := FGraph.Dict;
    if Assigned(Info.OnGetState) then
      Info.OnGetState(O.FObj, O.FAttrs)
    else
      GetPublished(O.FObj, O.FAttrs);
  end;
  { object.__getstate__ }
  State := O.FState;
  if State = nil then
  begin
    if (O.FAttrs <> nil) and (O.FAttrs.FCount > 0) then
      State := O.FAttrs;
    if (O.FSlotAttrs <> nil) and (O.FSlotAttrs.FCount > 0) then
      State := FTemp.Tuple([State, O.FSlotAttrs]);
  end;
  Result.State := State;
  if O.FListItems then
    Result.ListItems := O;
  if O.FDictItems then
    Result.DictItems := O;
  if O.FHow = phCall then
  begin
    Result.Func := O.FCls;
    Result.Args := O.FArgs;
    Exit;
  end;
  if FProto >= 2 then
  begin
    if (O.FKwargs <> nil) and (O.FKwargs.FCount > 0) then
    begin
      Result.Func := FGraph.Global('copyreg', '__newobj_ex__');
      Result.Args := FTemp.Tuple([O.FCls, O.FArgs, O.FKwargs]);
      Exit;
    end;
    List := nil;
    SetLength(List, O.FArgs.FCount + 1);
    List[0] := O.FCls;
    for N := 0 to O.FArgs.FCount - 1 do
      List[N + 1] := O.FArgs.FItems[N];
    Result.Func := FGraph.Global('copyreg', '__newobj__');
    Result.Args := TupleOf(FTemp, List);
    Exit;
  end;
  { copyreg._reduce_ex }
  if (O.FSlotAttrs <> nil) and (O.FState = nil) then
    raise EPickleTypeError.Create('a class that defines __slots__ ' +
      'without defining __getstate__ cannot be pickled');
  Base := BaseOf(O, Info);
  Result.Func := FGraph.Global('copyreg', '_reconstructor');
  Result.Args := FTemp.Tuple([O.FCls,
    FGraph.Global('builtins', KindNames[Base]),
    BaseValue(Self, O, Base, Info)]);
  { the items are in the value of the built-in class }
  Result.ListItems := nil;
  Result.DictItems := nil;
end;

function TPickler.ReduceValue(O: TPickleObject): TPickleReduce;
var
  Func: TPickleReducer;
begin
  Func := FindReducer(O);
  if Assigned(Func) then
    Result := Func(Self, O)
  else
    Result := ReduceEx(O);
end;

procedure TPickler.SaveReduce(const R: TPickleReduce; O: TPickleObject);
var
  ACls, AArgs, AKwargs, Func: TPickleObject;
  Number: Int64;
  Name: string;
  List: TPickleObjectArray;
begin
  if (R.Func = nil) or not (R.Func.FKind in [poGlobal, poInstance]) then
    raise EPicklingError.Create('first item of the tuple returned by ' +
      '__reduce__ must be callable');
  if (R.Args = nil) or (R.Args.FKind <> poTuple) then
    raise EPicklingError.Create('second item of the tuple returned by ' +
      '__reduce__ must be a tuple');
  Name := '';
  if (FProto >= 2) and (R.Func.FKind = poGlobal) then
    Name := R.Func.FText;
  if Name = '__newobj_ex__' then
  begin
    if R.Args.FCount <> 3 then
      raise EPicklingError.Create(Format('length of the NEWOBJ_EX ' +
        'argument tuple must be exactly 3, not %d', [R.Args.FCount]));
    ACls := R.Args.FItems[0];
    AArgs := R.Args.FItems[1];
    AKwargs := R.Args.FItems[2];
    if ACls.FKind <> poGlobal then
      raise EPicklingError.Create('first item from NEWOBJ_EX argument ' +
        'tuple must be a class, not ' + ACls.TypeName);
    if AArgs.FKind <> poTuple then
      raise EPicklingError.Create('second item from NEWOBJ_EX argument ' +
        'tuple must be a tuple, not ' + AArgs.TypeName);
    if AKwargs.FKind <> poDict then
      raise EPicklingError.Create('third item from NEWOBJ_EX argument ' +
        'tuple must be a dict, not ' + AKwargs.TypeName);
    if FProto >= 4 then
    begin
      Save(ACls);
      Save(AArgs);
      Save(AKwargs);
      { NEWOBJ_EX }
      WriteOp($92);
    end
    else
    begin
      { functools.partial(cls.__new__, cls, *args, **kwargs)() }
      Func := MakeInstance(FTemp, FGraph.Global('functools', 'partial'),
        FTemp.Tuple([FGraph.Global(ACls.FModule, ACls.FText +
        '.__new__')]), phCall);
      List := Copy(AArgs.FItems, 0, AArgs.FCount);
      Insert(ACls, List, 0);
      AKwargs := CopyDict(FTemp, AKwargs);
      if AKwargs.FCount = 0 then
        AKwargs := FGraph.None;
      Func.FState := FTemp.Tuple([Func.FArgs.FItems[0],
        TupleOf(FTemp, List), AKwargs, FGraph.None]);
      Save(Func);
      Save(FGraph.FEmptyTuple);
      WriteText('R');
    end;
  end
  else if Name = '__newobj__' then
  begin
    if R.Args.FCount < 1 then
      raise EPicklingError.Create('__newobj__ arglist is empty');
    ACls := R.Args.FItems[0];
    if ACls.FKind <> poGlobal then
      raise EPicklingError.Create(
        'args[0] from __newobj__ args is not a type');
    if (O <> nil) and (O.FKind = poInstance) and (O.FCls <> ACls) then
      raise EPicklingError.Create(
        'args[0] from __newobj__ args has the wrong class');
    Save(ACls);
    Save(TupleOf(FTemp, Copy(R.Args.FItems, 0, R.Args.FCount), 1));
    { NEWOBJ }
    WriteOp($81);
  end
  else
  begin
    Save(R.Func);
    Save(R.Args);
    WriteText('R');
  end;
  if O <> nil then
  begin
    { the arguments held the object: take the one that they made }
    if FMemo.Find(O, Number) then
    begin
      WriteText('0');
      MemoGet(Number);
      Exit;
    end;
    MemoPut(O);
  end;
  if R.ListItems <> nil then
    BatchList(R.ListItems, False);
  if R.DictItems <> nil then
    BatchDict(R.DictItems, False);
  if (R.State = nil) or (R.State.FKind = poNone) then
    Exit;
  if R.Setter = nil then
  begin
    Save(R.State);
    { BUILD }
    WriteText('b');
    Exit;
  end;
  { setter(obj, state), and its result is thrown away }
  Save(R.Setter);
  Save(O);
  Save(R.State);
  WriteOp($86);
  WriteText('R0');
end;

procedure TPickler.Save(O: TPickleObject; PersSave: Boolean);
var
  Number: Int64;
  R: TPickleReduce;
begin
  if O = nil then
    O := FGraph.None;
  { between two values is the place to end a frame }
  CommitFrame(False);
  if not PersSave and SavePersistent(O) then
    Exit;
  case O.FKind of
    poNone:
      begin
        WriteText('N');
        Exit;
      end;
    poBool:
      begin
        if FProto >= 2 then
          { NEWTRUE or NEWFALSE }
          WriteOp($89 - Ord(O.AsBool))
        else if O.AsBool then
          WriteText('I01'#10)
        else
          WriteText('I00'#10);
        Exit;
      end;
    poInt:
      begin
        SaveInt(O.FNumber);
        Exit;
      end;
    poFloat:
      begin
        SaveFloat(O.FFloat);
        Exit;
      end;
  end;
  { written before, so only point to it }
  if FMemo.Find(O, Number) then
  begin
    MemoGet(Number);
    Exit;
  end;
  if O.FKind = poStr then
  begin
    SaveStr(O);
    Exit;
  end;
  Inc(FDepth);
  if FDepth > MAX_DEPTH then
    raise EPickleRecursionError.Create('maximum recursion depth exceeded ' +
      'while pickling an object');
  case O.FKind of
    poBytes: SaveBytes(O);
    poByteArray: SaveByteArray(O);
    poBuffer: SaveBuffer(O);
    poList: SaveList(O);
    poTuple: SaveTuple(O);
    poDict: SaveDict(O);
    poSet: SaveSet(O);
    poFrozenSet: SaveFrozenSet(O);
  else
    begin
      if not ReducerOverride(O, R) then
      begin
        if O.FKind = poGlobal then
        begin
          { type(None), type(...) and type(NotImplemented) have no name in
            a module }
          if (O.FModule = 'builtins') and (O.FText = 'NoneType') then
            SaveCall(FGraph.Global('builtins', 'type'), [FGraph.None], O)
          else if (O.FModule = 'builtins') and (O.FText = 'ellipsis') then
            SaveCall(FGraph.Global('builtins', 'type'),
              [FGraph.Global('builtins', 'Ellipsis')], O)
          else if (O.FModule = 'builtins') and
            (O.FText = 'NotImplementedType') then
            SaveCall(FGraph.Global('builtins', 'type'),
              [FGraph.Global('builtins', 'NotImplemented')], O)
          else
            SaveGlobal(O, '');
          Dec(FDepth);
          Exit;
        end;
        R := ReduceValue(O);
      end;
      if R.Name <> '' then
        SaveGlobal(O, R.Name)
      else
        SaveReduce(R, O);
    end;
  end;
  Dec(FDepth);
end;
