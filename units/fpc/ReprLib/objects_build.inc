{ The values of src/reprlib_objects_goldens.py, from their JSON trees; for
  the tests of ReprLib and PPrint. }

function HexBytes(const H: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(H, 2 * I + 1, 2));
end;

function BuildObject(const T: TJsonValue): TPickleValue;

  function Values(const L: TJsonValue): TPickleValueArray;
  var
    I: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(L.Items));
    for I := 0 to High(L.Items) do
      Result[I] := BuildObject(L.Items[I]);
  end;

  function Dict(const L: TJsonValue): TPickleValue;
  var
    I: Integer;
  begin
    Result := Pickle.PickleDict;
    for I := 0 to High(L.Items) do
      Pickle.PickleDictSet(Result, BuildObject(L.Items[I].Items[0]),
        BuildObject(L.Items[I].Items[1]));
  end;

  function Names(const L: TJsonValue): TStringArray;
  var
    I: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(L.Items));
    for I := 0 to High(L.Items) do
      Result[I] := L.Items[I].Items[0].StringValue;
  end;

  function Fields(const L: TJsonValue): TPickleValueArray;
  var
    I: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(L.Items));
    for I := 0 to High(L.Items) do
      Result[I] := BuildObject(L.Items[I].Items[1]);
  end;

var
  Kind, S: string;
  V: TPickleValue;
begin
  Kind := T.Items[0].StringValue;
  S := '';
  if T.Items[1].Kind = jkString then
    S := T.Items[1].StringValue;
  if Kind = 'p' then
    Result := Pickle.PickleLoads(HexBytes(S))
  else if (Kind = 'l') or (Kind = 't') then
  begin
    if Kind = 'l' then
      Result := Pickle.PickleList
    else
      Result := Pickle.PickleTuple;
    for V in Values(T.Items[1]) do
      Pickle.PickleListAppend(Result, V);
  end
  else if Kind = 'd' then
    Result := Dict(T.Items[1])
  else if Kind = 'od' then
    Result := ReprLib.PyOrderedDict(Dict(T.Items[2]), S)
  else if Kind = 'dd' then
  begin
    V := Pickle.PickleNone;
    if T.Items[2].StringValue <> '' then
      V := Pickle.PickleGlobal(T.Items[2].StringValue.Split([' '])[0],
        T.Items[2].StringValue.Split([' '])[1]);
    Result := ReprLib.PyDefaultDict(V, Dict(T.Items[3]), S);
  end
  else if Kind = 'c' then
    Result := ReprLib.PyCounter(Dict(T.Items[2]), S)
  else if Kind = 'cm' then
    Result := ReprLib.PyChainMap(Values(T.Items[2]), S)
  else if Kind = 'dq' then
    Result := ReprLib.PyDeque(Values(T.Items[3]), T.Items[2].IntValue, S)
  else if Kind = 'ud' then
    Result := ReprLib.PyUserDict(BuildObject(T.Items[1]))
  else if Kind = 'ul' then
    Result := ReprLib.PyUserList(BuildObject(T.Items[1]))
  else if Kind = 'us' then
    Result := ReprLib.PyUserString(S)
  else if Kind = 'ns' then
    Result := ReprLib.PySimpleNamespace(Names(T.Items[2]),
      Fields(T.Items[2]), S)
  else if Kind = 'mp' then
    Result := ReprLib.PyMappingProxy(BuildObject(T.Items[1]))
  else if Kind = 'dc' then
    Result := ReprLib.PyDataclass(S, Names(T.Items[2]), Fields(T.Items[2]))
  else
    Result := ReprLib.PyArray(S[1], Values(T.Items[2]));
end;
