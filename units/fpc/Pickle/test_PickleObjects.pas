program test_PickleObjects;

{ Tests of the unit PickleObjects. The goldens were recorded from CPython
  3.12.13 by src/pickle_objects_goldens.py: pickles of graphs of objects,
  what CPython writes after reading each of them, odd and broken streams,
  and the options of the classes Pickler and Unpickler. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, MD5, Pickle, PickleObjects,
  PickleCopyReg, CopyReg;

{$I pickle_objects_goldens.inc}

function Hex(const Data: TByteArray): string;
var
  N: Integer;
begin
  Result := '';
  SetLength(Result, Length(Data) * 2);
  for N := 0 to High(Data) do
  begin
    Result[N * 2 + 1] := LowerCase(HexStr(Data[N] shr 4, 1))[1];
    Result[N * 2 + 2] := LowerCase(HexStr(Data[N] and 15, 1))[1];
  end;
end;

function UnHex(const S: string): TByteArray;
var
  N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S) div 2);
  for N := 0 to High(Result) do
    Result[N] := StrToInt('$' + Copy(S, N * 2 + 1, 2));
end;

function Fields(const S: string): TStringArray;
var
  N, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for N := 1 to Length(S) + 1 do
    if (N > Length(S)) or (S[N] = '|') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, N - Start);
      Start := N + 1;
    end;
end;

{ the error as the golden script writes it }
function ErrorText(E: Exception): string;
var
  Name: string;
begin
  Name := E.ClassName;
  if Copy(Name, 1, 7) = 'EPickle' then
    System.Delete(Name, 1, 7)
  else
    System.Delete(Name, 1, 1);
  Result := '!' + Name + ': ' + E.Message;
end;

{ the text in the goldens up to the part that depends on the system }
function Plain(const S: string): string;
begin
  Result := S;
  if Copy(S, 1, 16) = '!RecursionError:' then
    Result := '!RecursionError:';
end;

{ ---- graphs ---- }

procedure SayClasses;
begin
  { what a pickle doesn't tell }
  PickleClass('shapes', 'NT').Base := poTuple;
  PickleClass('shapes', 'NT').NamedTuple := True;
  PickleClass('shapes', 'MyTuple').Base := poTuple;
  PickleClass('shapes', 'MyInt').Base := poInt;
  PickleClass('shapes', 'MyStr').Base := poStr;
  PickleClass('shapes', 'MyFloat').Base := poFloat;
  PickleClass('shapes', 'MyBytes').Base := poBytes;
  PickleClass('shapes', 'MyList').Base := poList;
  PickleClass('shapes', 'MyDict').Base := poDict;
  PickleClass('shapes', 'Args').Base := poInstance;
  PickleClass('shapes', 'Color').ByValue := True;
end;

procedure RunGraphs;
var
  Row: string;
  F: TStringArray;
  N, P, Q, At: Integer;
  G: TPickleGraph;
  O: TPickleObject;
  Got, Wanted: string;
begin
  for N := 0 to High(Graphs) do
  begin
    Row := Graphs[N];
    F := Fields(Row);
    At := 7;
    for P := 0 to 5 do
    begin
      if F[P + 1][1] = '!' then
        Continue;
      G := TPickleGraph.Create;
      try
        O := nil;
        try
          O := G.Loads(UnHex(F[P + 1]));
        except
          on E: Exception do
            CheckStr('', ErrorText(E), F[0] + ' read from ' + IntToStr(P));
        end;
        for Q := 0 to 5 do
        begin
          Wanted := F[At];
          Inc(At);
          if Wanted = '=' then
            Wanted := F[Q + 1];
          if (O = nil) or (Wanted = '?') then
            Continue;
          try
            Got := Hex(G.Dumps(O, Q));
          except
            on E: Exception do
              Got := ErrorText(E);
          end;
          CheckStr(Plain(Wanted), Plain(Got), Format('%s from %d to %d',
            [F[0], P, Q]));
        end;
      finally
        G.Free;
      end;
    end;
  end;
end;

{ ---- streams ---- }

procedure RunStreams;
var
  N: Integer;
  F: TStringArray;
  G: TPickleGraph;
  Got: string;
begin
  for N := 0 to High(Streams) do
  begin
    F := Fields(Streams[N]);
    G := TPickleGraph.Create;
    try
      try
        Got := 'ok ' + Hex(G.Dumps(G.Loads(UnHex(F[1]))));
      except
        on E: Exception do
          Got := ErrorText(E);
      end;
    finally
      G.Free;
    end;
    CheckStr(Plain(F[2]), Plain(Got), F[0] + ' ' + F[1]);
  end;
end;

{ ---- the classes Pickler and Unpickler ---- }

type
  TStore = class(TPickler)
  public
    AsText: Boolean;
  protected
    function PersistentId(O: TPickleObject): TPickleObject; override;
  end;

  TRestore = class(TUnpickler)
  protected
    function PersistentLoad(Pid: TPickleObject): TPickleObject; override;
  end;

  TOverride = class(TPickler)
  protected
    function ReducerOverride(O: TPickleObject; out R: TPickleReduce):
      Boolean; override;
  end;

  TOnlyPoint = class(TUnpickler)
  protected
    function FindClass(const AModule, AName: string): TPickleObject;
      override;
  end;

  TKeeper = class
    Kept: array of TPickleObject;
    function Keep(Buffer: TPickleObject): Boolean;
  end;

function TStore.PersistentId(O: TPickleObject): TPickleObject;
begin
  Result := nil;
  if (O.Kind <> poInstance) or (O.Cls.Name <> 'Point') then
    Exit;
  if AsText then
    Result := Temporary.Str('point ' + IntToStr(O.Attr['x'].AsInt))
  else
    Result := Temporary.Tuple([O.Attr['x'], O.Attr['y']]);
end;

function TRestore.PersistentLoad(Pid: TPickleObject): TPickleObject;
begin
  Result := Graph.List(['loaded', Pid]);
end;

function TOverride.ReducerOverride(O: TPickleObject; out R: TPickleReduce):
  Boolean;
begin
  R := NoReduce;
  Result := True;
  R.Func := Graph.Global('shapes', 'Empty');
  R.Args := Graph.Tuple([]);
  if (O.Kind = poInstance) and (O.Cls.Name = 'Point') then
    R.State := Temporary.Dict([Graph.Intern('from'), O.Attr['x']])
  else if (O.Kind <> poGlobal) or (O.Name <> 'function') then
    Result := False;
end;

function TOnlyPoint.FindClass(const AModule, AName: string): TPickleObject;
begin
  if (AModule <> 'shapes') or (AName <> 'Point') then
    raise EUnpicklingError.Create('global ''' + AModule + '.' + AName +
      ''' is forbidden');
  Result := inherited FindClass(AModule, AName);
end;

function TKeeper.Keep(Buffer: TPickleObject): Boolean;
begin
  SetLength(Kept, Length(Kept) + 1);
  Kept[High(Kept)] := Buffer;
  Result := False;
end;

function TableReducer(P: TPickler; O: TPickleObject): TPickleReduce;
begin
  Result := NoReduce;
  Result.Func := P.Graph.Global('shapes', 'Point');
  Result.Args := P.Temporary.Tuple([O.Attr['x'], 'table']);
end;

function SetterReducer(P: TPickler; O: TPickleObject): TPickleReduce;
begin
  Result := NoReduce;
  Result.Func := P.Graph.Global('shapes', 'Empty');
  Result.Args := P.Graph.Tuple([]);
  Result.State := P.Temporary.Dict([P.Graph.Intern('x'), O.Attr['x']]);
  Result.ListItems := P.Temporary.List([1, 2]);
  Result.DictItems := P.Temporary.Dict([3, 4]);
  Result.Setter := P.Graph.Global('shapes', 'setter');
end;

function Scenario(const Name: string): string;
var
  N: Integer;
  F: TStringArray;
begin
  for N := 0 to High(Scenarios) do
  begin
    F := Fields(Scenarios[N]);
    if F[0] = Name then
      Exit(F[1]);
  end;
  Result := 'no golden for ' + Name;
end;

var
  Stream: TMemoryStream;

function Written: string;
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Stream.Size);
  if Stream.Size > 0 then
    Move(Stream.Memory^, Data[0], Stream.Size);
  Stream.Clear;
  Result := Hex(Data);
end;

procedure RunScenarios;
var
  G: TPickleGraph;
  P, N: Integer;
  Pt, L, V: TPickleObject;
  Store: TStore;
  Restore: TRestore;
  Over: TOverride;
  Pick: TPickler;
  Keeper: TKeeper;
  U: TUnpickler;
  S, Num: string;
  Old: TMemoryStream;

  procedure Decode(const Encoding, Errors: string);
  begin
    Old.Position := 0;
    U := TUnpickler.Create(G, Old, True, Encoding, Errors);
    try
      CheckStr(Scenario(Encoding + ' ' + Errors), Hex(G.Dumps(U.Load)),
        'encoding ' + Encoding);
    finally
      U.Free;
    end;
  end;

begin
  Stream := TMemoryStream.Create;
  G := TPickleGraph.Create;
  for P := 0 to 5 do
  begin
    Num := ' ' + IntToStr(P);
    Pt := G.Instance('shapes', 'Point');
    Pt.Attr['x'] := G.Int(5);
    Pt.Attr['y'] := G.Int(6);
    V := G.List([Pt, 'x', Pt, G.Instance('shapes', 'Empty')]);
    Store := TStore.Create(G, Stream, P);
    Store.AsText := True;
    Store.Dump(V);
    Store.Free;
    Stream.Position := 0;
    Restore := TRestore.Create(G, Stream);
    L := Restore.Load;
    Restore.Free;
    CheckStr(Scenario('persistent id' + Num), Written, 'persistent id' + Num);
    CheckStr(Scenario('persistent load' + Num), Hex(G.Dumps(L)),
      'persistent load' + Num);
    if P > 0 then
    begin
      Store := TStore.Create(G, Stream, P);
      Store.Dump(V);
      Store.Free;
      CheckStr(Scenario('persistent tuple' + Num), Written,
        'persistent tuple' + Num);
    end;
    Over := TOverride.Create(G, Stream, P);
    Over.Dump(G.List([Pt, G.Global('shapes', 'function'), Pt,
      G.Instance('shapes', 'Empty')]));
    Over.Free;
    CheckStr(Scenario('override' + Num), Written, 'override' + Num);

    L := G.List([1, 'text in both']);
    Pick := TPickler.Create(G, Stream, P);
    Pick.Dump(L);
    Pick.Dump(G.List([L, L[1]]));
    Pick.Free;
    { two pickles, one after the other }
    Stream.Position := 0;
    U := TUnpickler.Create(G, Stream);
    CheckInt(1, U.Load[0].AsInt, 'the first of two');
    CheckInt(2, U.Load.Count, 'the second of two');
    U.Free;
    CheckStr(Scenario('two dumps' + Num), Written, 'two dumps' + Num);

    Pick := TPickler.Create(G, Stream, P);
    Pick.Dump(L);
    Pick.ClearMemo;
    Pick.Dump(L);
    Pick.Free;
    CheckStr(Scenario('clear memo' + Num), Written, 'clear memo' + Num);

    Pick := TPickler.Create(G, Stream, P);
    Pick.Fast := True;
    Pick.Dump(G.List([L, L, G.Tuple([L, L]), G.Dict(['a', L]), 'a', 'a',
      G.Instance('shapes', 'Empty')]));
    Pick.Free;
    CheckStr(Scenario('fast' + Num), Written, 'fast' + Num);

    Pick := TPickler.Create(G, Stream, P);
    Pick.RegisterReducer('shapes', 'Point', @TableReducer);
    Pick.Dump(G.List([Pt, Pt]));
    Pick.Free;
    CheckStr(Scenario('dispatch table' + Num), Written,
      'dispatch table' + Num);

    RegisterClassReducer('shapes', 'Point', @TableReducer);
    CheckStr(Scenario('dispatch table' + Num), Hex(G.Dumps(
      G.List([Pt, Pt]), P)), 'RegisterClassReducer' + Num);
    RegisterClassReducer('shapes', 'Point', nil);

    if P >= 2 then
    begin
      Pick := TPickler.Create(G, Stream, P);
      Pick.RegisterReducer('shapes', 'Point', @SetterReducer);
      Pick.Dump(Pt);
      Pick.Free;
      CheckStr(Scenario('setter' + Num), Written, 'setter' + Num);
    end;

    V := G.List([G.Instance('shapes', 'Empty'), G.Global('builtins', 'int'),
      G.Global('collections', 'UserDict'), G.Global('builtins', 'range')]);
    CheckStr(Scenario('no fix' + Num), Hex(G.Dumps(V, P, False)),
      'without the names of Python 2' + Num);
    V.Append(G.Global('builtins', 'map'));
    V.Append(G.Global('builtins', 'ConnectionError'));
    V.Append(G.Global('queue', 'Queue'));
    V.Append(G.Global('urllib.parse', 'quote'));
    CheckStr(Scenario('fix' + Num), Hex(G.Dumps(V, P)),
      'the names of Python 2' + Num);

    CopyReg.AddExtension('shapes', 'Point', 7);
    CopyReg.AddExtension('shapes', 'Empty', 700);
    CopyReg.AddExtension('shapes', 'MyList', 70000);
    L := G.Instance('shapes', 'Point');
    L.Attr['x'] := G.Int(1);
    L.Attr['y'] := G.Int(2);
    V := G.List([G.Global('shapes', 'Point'), L,
      G.Instance('shapes', 'Empty'), G.Instance('shapes', 'MyList'),
      G.Global('shapes', 'Point')]);
    CheckStr(Scenario('extensions' + Num), Hex(G.Dumps(V, P)),
      'extensions' + Num);
    CheckStr(Scenario('extensions' + Num),
      Hex(G.Dumps(G.Loads(G.Dumps(V, P)), P)), 'extensions, read' + Num);
    CopyReg.ClearExtensionRegistry;
  end;

  Pick := TPickler.Create(G, Stream, 4);
  Pick.Fast := True;
  L := G.List;
  L.Append(L);
  S := '';
  try
    Pick.Dump(L);
  except
    on E: Exception do
      S := ErrorText(E);
  end;
  CheckStr(Scenario('fast circle'), Copy(S, 1, Pos(' at 0x', S) - 1),
    'a circle with Fast');
  Pick.Free;
  Stream.Clear;

  for N := 0 to 1 do
  begin
    Num := ' ' + IntToStr(N);
    V := G.Buffer(BytesOf('buffer data'), N = 1);
    CheckStr(Scenario('in band' + Num), Hex(G.Dumps(G.List([V, V]), 5)),
      'in band' + Num);
    Keeper := TKeeper.Create;
    Pick := TPickler.Create(G, Stream, 5, True, @Keeper.Keep);
    Pick.Dump(G.List([V, 1, V]));
    Pick.Free;
    Stream.Position := 0;
    U := TUnpickler.Create(G, Stream);
    U.SetBuffers([Keeper.Kept[0], Keeper.Kept[1]]);
    L := U.Load;
    U.Free;
    CheckStr(Scenario('out of band' + Num), Written, 'out of band' + Num);
    Check((L[0] = V) and (L[2] = V), 'the buffers, read' + Num);
    Check((Length(Keeper.Kept) = 2) and (Keeper.Kept[1] = V),
      'BufferCallback');
    Keeper.Free;
    S := '';
    try
      G.Dumps(V, 4);
    except
      on E: Exception do
        S := ErrorText(E);
    end;
    CheckStr(Scenario('protocol 4 buffer' + Num), S, 'protocol 4 buffer');
  end;
  S := '';
  try
    G.Dumps(V, 6);
  except
    on E: Exception do
      S := ErrorText(E);
  end;
  CheckStr(Scenario('protocol 6'), S, 'protocol 6');
  S := '';
  Keeper := TKeeper.Create;
  try
    TPickler.Create(G, Stream, 4, True, @Keeper.Keep);
  except
    on E: Exception do
      S := ErrorText(E);
  end;
  Keeper.Free;
  CheckStr(Scenario('callback needs 5'), S, 'callback needs 5');

  Old := TMemoryStream.Create;
  S := '(S''caf\xe9'''#10'U'#2#$E9'!T'#1#0#0#0'at.';
  Old.WriteBuffer(S[1], Length(S));
  Old.Position := 0;
  S := '';
  U := TUnpickler.Create(G, Old);
  try
    U.Load;
  except
    on E: Exception do
      S := ErrorText(E);
  end;
  U.Free;
  CheckStr(Scenario('ASCII'), S, 'the strings of Python 2 are ASCII');
  Decode('latin1', 'strict');
  Decode('bytes', 'strict');
  Decode('utf-8', 'replace');
  Decode('ASCII', 'ignore');
  Decode('cp1252', 'strict');
  Old.Free;

  { find_class() of a program that reads only what it knows }
  Stream.Clear;
  Pick := TPickler.Create(G, Stream);
  Pick.Dump(Pt);
  Pick.Dump(G.Global('os', 'system'));
  Pick.Free;
  Stream.Position := 0;
  U := TOnlyPoint.Create(G, Stream);
  CheckInt(6, U.Load.Attr['y'].AsInt, 'an allowed class');
  S := '';
  try
    U.Load;
  except
    on E: EUnpicklingError do
      S := E.Message;
  end;
  CheckStr('global ''os.system'' is forbidden', S, 'FindClass');
  U.Free;
  G.Free;
  Stream.Free;
end;

{ ---- large values ---- }

procedure RunLarge;
var
  G: TPickleGraph;
  V: array[0..3] of TPickleObject;
  N, P: Integer;
  F: TStringArray;
  Data: TByteArray;

  function Numbers(Count: Integer; O: TPickleObject; Keys: Boolean):
    TPickleObject;
  var
    I: Integer;
  begin
    for I := 0 to Count - 1 do
      if Keys then
        O.Put(I, G.None)
      else
        O.Append(I);
    Result := O;
  end;

  function My(const Name: string; Count: Integer): TPickleObject;
  begin
    Result := Numbers(Count, G.Instance('shapes', Name), Name = 'MyDict');
  end;

begin
  G := TPickleGraph.Create;
  V[0] := G.List([StringOfChar('a', 70000),
    G.Bytes(StringOfChar('b', 70000)), 'small',
    G.ByteArray(StringOfChar(#0, 70000))]);
  V[1] := G.List([Numbers(1000, G.List, False),
    Numbers(1001, G.List, False), Numbers(1000, G.Dict, True),
    Numbers(1001, G.Dict, True)]);
  V[2] := G.List([My('MyList', 1000), My('MyList', 1001),
    My('MyList', 2002)]);
  V[3] := G.List([My('MyDict', 1000), My('MyDict', 1001),
    My('MyDict', 2002)]);
  for N := 0 to High(Large) do
  begin
    F := Fields(Large[N]);
    P := N mod 6;
    Data := G.Dumps(V[N div 6], P);
    CheckStr(F[1], MD5Print(MD5Buffer(Data[0], Length(Data))),
      'large ' + F[0]);
    CheckStr(F[1], MD5Print(MD5Buffer(
      G.Dumps(G.Loads(Data), P)[0], Length(Data))), 'large, read ' + F[0]);
  end;
  G.Free;
end;

{ ---- Pascal objects ---- }

type
  TPoint3 = class
    X, Y: Integer;
    Next: TPoint3;
  end;

  TSettings = class(TPersistent)
  private
    FTitle: string;
    FWidth: Integer;
    FRatio: Double;
    FOpen: Boolean;
    FOther: TSettings;
  published
    property Title: string read FTitle write FTitle;
    property Width: Integer read FWidth write FWidth;
    property Ratio: Double read FRatio write FRatio;
    property Open: Boolean read FOpen write FOpen;
    property Other: TSettings read FOther write FOther;
  end;

var
  Alive: Integer = 0;

function MakePoint(ACls, AArgs: TPickleObject): TObject;
begin
  Inc(Alive);
  if (ACls = nil) or (AArgs = nil) then ;
  Result := TPoint3.Create;
end;

procedure GetPoint(Obj: TObject; State: TPickleObject);
begin
  State.Attr['x'] := State.Graph.Int(TPoint3(Obj).X);
  State.Attr['y'] := State.Graph.Int(TPoint3(Obj).Y);
  State.Attr['next'] := State.Graph.Wrap(TPoint3(Obj).Next);
end;

procedure SetPoint(Obj: TObject; State: TPickleObject);
begin
  TPoint3(Obj).X := State.Attr['x'].AsInt;
  TPoint3(Obj).Y := State.Attr['y'].AsInt;
  TPoint3(Obj).Next := State.Attr['next'].Obj as TPoint3;
end;

function Twice(U: TUnpickler; Args: TPickleObject): TPickleObject;
begin
  Result := U.Graph.Int(Args[0].AsInt * 2);
end;

procedure RunPascal;
var
  G: TPickleGraph;
  A, B, C: TPoint3;
  S, T: TSettings;
  P, N: Integer;
  O: TPickleObject;
  Failed: string;
  V: Pickle.TPickleValue;
begin
  RegisterPickleClass(TPoint3, 'geometry', 'Point', @MakePoint, @GetPoint,
    @SetPoint);
  RegisterPickleClass(TSettings, 'config', 'Settings');
  for P := 0 to 5 do
  begin
    A := TPoint3.Create;
    B := TPoint3.Create;
    A.X := 3;
    A.Y := 4;
    A.Next := B;
    B.X := P;
    B.Next := A;
    G := TPickleGraph.Create;
    O := G.Loads(G.Dumps(G.List([G.Wrap(A), G.Wrap(B), G.Wrap(A)]), P));
    Check(G.Wrap(A) = G.Wrap(A), 'Wrap gives one object');
    C := O[0].Obj as TPoint3;
    Check((C <> A) and (C.X = 3) and (C.Y = 4), 'a Pascal object, read');
    Check((C.Next = O[1].Obj) and (C.Next.Next = C) and (C.Next.X = P),
      'two objects that know each other');
    Check(O[2].Obj = C, 'the same object again');
    G.Free;
    C.Next.Free;
    C.Free;
    A.Free;
    B.Free;
    Dec(Alive, 2);

    S := TSettings.Create;
    S.Title := 'Gr'#$C3#$BC#$C3#$9F'e';
    S.Width := 640;
    S.Ratio := 1.5;
    S.Open := True;
    S.Other := S;
    G := TPickleGraph.Create;
    T := G.Loads(G.Dumps(G.Wrap(S), P)).Obj as TSettings;
    Check((T.Title = S.Title) and (T.Width = 640) and (T.Ratio = 1.5) and
      T.Open and (T.Other = T), 'published properties');
    G.Free;
    S.Free;
    T.Free;
  end;
  { objects that were made before an error are freed }
  G := TPickleGraph.Create;
  A := TPoint3.Create;
  for N := 1 to 3 do
    try
      G.Loads(Copy(G.Dumps(G.Wrap(A), 2), 0, 50));
    except
      on EUnpicklingError do
        Dec(Alive);
    end;
  CheckInt(0, Alive, 'no object is left after an error');
  A.Free;
  Failed := '';
  try
    G.Wrap(G.List);
  except
    on E: Exception do
      Failed := E.Message;
  end;
  CheckStr('', Failed, 'Wrap of an object of the graph');

  RegisterPickleFunction('shapes', 'twice', @Twice);
  CheckInt(42, G.Loads(G.Dumps(G.CallOf('shapes', 'twice', [21]))).AsInt,
    'RegisterPickleFunction');

  { values of the unit Pickle, and back }
  V := Pickle.PickleList;
  Pickle.PickleListAppend(V, Pickle.PickleInt(5));
  Pickle.PickleListAppend(V, Pickle.PickleStr('text'));
  Pickle.PickleListAppend(V, Pickle.PickleDate(2026, 1, 2));
  Check(Pickle.PickleEqual(V, G.FromValue(V).ToValue), 'FromValue, ToValue');
  O := G.List;
  O.Append(O);
  Failed := '';
  try
    O.ToValue;
  except
    on E: EPickleTypeError do
      Failed := E.Message;
  end;
  Check(Failed <> '', 'a circle is no value');

  { containers }
  O := G.Dict(['a', 1, 2, 'two', 1.0, 'one', True, 'true']);
  CheckInt(3, O.Count, '1.0 and True are one key');
  CheckStr('true', O.Lookup(1).AsStr, 'Lookup');
  Check(O.Remove(2) and not O.Remove(2) and (O.Lookup(2) = nil), 'Remove');
  CheckStr('a', O.Keys[0].AsStr, 'the order of the keys');
  O := G.NewSet([1, 2, 1, 'x']);
  Check((O.Count = 3) and not O.Add(2) and O.Add(3) and O.Contains('x'),
    'a set');
  Check(PickleSame(G.Tuple([1, 'a']), G.Tuple([1.0, 'a'])), 'PickleSame');
  Failed := '';
  try
    O.Add(G.List);
  except
    on E: EPickleTypeError do
      Failed := E.Message;
  end;
  CheckStr('unhashable type: ''list''', Failed, 'unhashable');
  G.Free;
end;

begin
  SayClasses;
  RunGraphs;
  RunStreams;
  RunScenarios;
  RunLarge;
  RunPascal;
  Halt(Ord(TestFinish <> 0));
end.
