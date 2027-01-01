{ Runs the programs of multiprocessing_goldens.inc, which has what CPython
  3.12 logged for them; src/multiprocessing_goldens.py explains the
  programs. Each one runs in a process of its own, which is this program
  with the arguments: program number method directory.

    test_Multiprocessing [number [fork | spawn | forkserver]]

  shows the logs of one program. }
program test_Multiprocessing;

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

uses
  {$IFDEF UNIX} cthreads, BaseUnix, {$ELSE} Windows, {$ENDIF}
  SysUtils, Classes, Math, Process, PyTypes, PyErrors, BigNum, Pickle, Json,
  Threading, SocketX, TestKit, Multiprocessing, MpXmlRpc;

{$I multiprocessing_goldens.inc}

const
  TIME_LIMIT = 90000;     { ms for one program }
  SLOTS = 4;              { programs at a time }

type
  TStartMethod = (smFork, smSpawn, smForkserver);

const
  METHODS: array[TStartMethod] of string = ('fork', 'spawn', 'forkserver');

type
  TVar = record
    Name: string;
    V: TPickleValue;
    Obj: TObject;
    Borrowed: Boolean;
  end;

  { the result of an operation }
  TRes = record
    V: TPickleValue;
    Obj: TObject;
    Borrowed: Boolean;
    IsText: Boolean;      { V is logged as it is }
  end;

  TProgram = class
  private
    FSource: string;
    FSteps: TJsonValue;
    FVars: array of TVar;
    function Find(const Name: string): Integer;
    function VarOf(const Name: string): Integer;
    procedure Put(const Name: string; const R: TRes);
    procedure FreeVar(I: Integer);
    function Value(const J: TJsonValue): TPickleValue;
    function Call(const Op: string; const A: TJsonValue): TRes;
    function Func(const Op: string; const A: TJsonValue): TRes;
    function Item(Obj: TObject; const V, Args: TPickleValue;
      const How: string): TRes;
    function Method(Obj: TObject; const Name: string;
      const Args: TPickleValue): TRes;
    function PoolProxyMethod(P: TMpPoolProxy; const Name: string;
      const A: TJsonValue): TRes;
    { a part of a structure; with Store it gets the value X }
    function Field(O: TObject; const Path, X: TPickleValue;
      Store: Boolean): TPickleValue;
    function PoolMethod(P: TMpPool; const Name: string;
      const A: TJsonValue): TRes;
    procedure Step(const S: TJsonValue);
    procedure OnValue(const V: TPickleValue);
    procedure OnError(E: Exception);
  public
    constructor Create(const ASource: string);
    procedure Log(const S: string);
    procedure Run(const Name: string);
    procedure FreeVars;
  end;

  EProgram = class(Exception);

var
  Current: TProgram;
  LogDir: string;
  Started: TPickleValue;      { set by Init }

{$IFDEF UNIX}
procedure ExitNow(Code: LongInt); cdecl; external 'c' name '_exit';
{$ENDIF}

{ ---- functions for pools and managers ---- }

function Arg(const Args: TPickleValue; I: Integer): TPickleValue;
begin
  Result := PickleNone;
  if I < Length(Args.Items) then
    Result := Args.Items[I];
end;

function Sq(const Args: TPickleValue): TPickleValue;
begin
  Result := PickleInt(Sqr(MpInt(Arg(Args, 0))));
end;

function DivOf(const Args: TPickleValue): TPickleValue;
var
  A, B, Q: Int64;
begin
  A := MpInt(Arg(Args, 0));
  B := MpInt(Arg(Args, 1));
  if B = 0 then
    raise EMpOtherError.CreateNamed('ZeroDivisionError',
      'integer division or modulo by zero');
  Q := A div B;
  if (A mod B <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Q);
  Result := PickleInt(Q);
end;

function Fail(const Args: TPickleValue): TPickleValue;
begin
  raise EPyValueError.Create(MpText(Arg(Args, 0)));
  Result := PickleNone;
end;

function Slow(const Args: TPickleValue): TPickleValue;
begin
  Sleep(Round(MpFloat(Arg(Args, 0)) * 1000));
  Result := Arg(Args, 1);
end;

function PidOf(const Args: TPickleValue): TPickleValue;
begin
  Result := PickleInt(GetProcessID);
  Assert(Length(Args.Items) = 1);
end;

function Daemon(const Args: TPickleValue): TPickleValue;
begin
  Result := PickleBool(MpCurrentProcess.Daemon);
  Assert(Length(Args.Items) = 1);
end;

function Add(const Args: TPickleValue): TPickleValue;
var
  I: Integer;
  N: Int64;
begin
  N := 0;
  for I := 0 to High(Args.Items) do
    N := N + MpInt(Args.Items[I]);
  Result := PickleInt(N);
end;

procedure Init(const Args: TPickleValue);
begin
  Started := Arg(Args, 0);
end;

procedure BadInit(const Args: TPickleValue);
begin
  raise EPyRuntimeError.Create(MpRepr(Arg(Args, 0)));
end;

function GetInit(const Args: TPickleValue): TPickleValue;
begin
  Result := Started;
  Assert(Length(Args.Items) = 1);
end;

function Quit(const Args: TPickleValue): TPickleValue;
var
  P: TMpProcess;
begin
  { os._exit }
  P := MpCurrentProcess;
  Result := PickleNone;
  if P <> nil then
    {$IFDEF UNIX}
    ExitNow(MpInt(Arg(Args, 0)));
    {$ELSE}
    TerminateProcess(GetCurrentProcess, MpInt(Arg(Args, 0)));
    {$ENDIF}
end;

procedure SlowProc(const Args: TPickleValue);
begin
  Slow(Args);
end;

function Nested(const Args: TPickleValue): TPickleValue;
var
  P: TMpProcess;
begin
  Result := PickleNone;
  P := TMpProcess.Create(@SlowProc, [Length(Args.Items) - 1]);
  try
    try
      P.Start;
    except
      on E: EPyAssertionError do
        Result := PickleStr(E.Message);
    end;
  finally
    P.Free;
  end;
end;

function KwOf(const Args, Kwds: TPickleValue): TPickleValue;
var
  I, J: Integer;
  T, Pairs: TPickleValue;
begin
  Pairs := PickleList;
  for I := 0 to High(Kwds.Keys) do
    PickleListAppend(Pairs, MpArgs([@Kwds.Keys[I], @Kwds.DictValues[I]]));
  for I := 1 to High(Pairs.Items) do
    for J := I downto 1 do
      if MpLess(Pairs.Items[J], Pairs.Items[J - 1]) then
      begin
        T := Pairs.Items[J];
        Pairs.Items[J] := Pairs.Items[J - 1];
        Pairs.Items[J - 1] := T;
      end;
  Result := MpArgs([@Args, @Pairs]);
end;

function SendTo(const Args: TPickleValue): TPickleValue;
var
  C: TMpConnection;
begin
  C := TMpConnection(MpObj(Args.Items[0]));
  C.Send(Args.Items[1]);
  C.Free;
  Result := PickleNone;
end;

procedure Action(const Args: TPickleValue);
begin
  Assert(Args.Items = nil);
  Current.Log('action');
end;

type
  TCounter = class(TMpManaged)
  private
    FLock: TThrLock;
    FN: Int64;
  public
    constructor Create(const Args, Kwds: TPickleValue); override;
    destructor Destroy; override;
    function Exposed: TStringArray; override;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; override;
    function Repr: string; override;
  end;

constructor TCounter.Create(const Args, Kwds: TPickleValue);
begin
  inherited Create(Args, Kwds);
  FLock := TThrLock.Create;
  if Args.Items <> nil then
    FN := MpInt(Args.Items[0]);
end;

destructor TCounter.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TCounter.Exposed: TStringArray;
begin
  Result := ['step', 'fail'];
end;

function TCounter.Call(const Method: string; const Args,
  Kwds: TPickleValue): TPickleValue;
begin
  if Method = 'fail' then
    raise EPyRuntimeError.Create(MpText(Args.Items[0]));
  FLock.Acquire;
  if Args.Items = nil then
    Inc(FN)
  else
    FN := FN + MpInt(Args.Items[0]);
  Result := PickleInt(FN);
  FLock.Release;
end;

function TCounter.Repr: string;
begin
  Result := 'Counter(' + IntToStr(FN) + ')';
end;

var
  SharedCounter: TCounter = nil;

function TheCounter(const Args: TPickleValue): TMpManaged;
begin
  if SharedCounter = nil then
    SharedCounter := TCounter.Create(MpArgs([100]), PickleDict);
  Result := SharedCounter;
  Assert(Args.Items = nil);
end;

function FuncOf(const Name: string): TMpFunc;
begin
  case Name of
    'sq': Result := @Sq;
    'div': Result := @DivOf;
    'fail': Result := @Fail;
    'slow': Result := @Slow;
    'pid': Result := @PidOf;
    'daemon': Result := @Daemon;
    'add': Result := @Add;
    'getinit': Result := @GetInit;
    'quit': Result := @Quit;
    'nested': Result := @Nested;
    'sendto': Result := @SendTo;
  else
    raise EProgram.Create('function ' + Name);
  end;
end;

function InitOf(const Name: string): TMpProc;
begin
  case Name of
    '': Result := nil;
    'init': Result := @Init;
    'badinit': Result := @BadInit;
  else
    raise EProgram.Create('initializer ' + Name);
  end;
end;

{ ---- the programs ---- }

procedure Section(const Args: TPickleValue); forward;

var
  Point, Mixed, Nested_, Either: TMpStructType;

procedure MakeTypes;
begin
  Point := TMpStructType.Create('Point').Field('x', 'd').Field('y', 'd');
  Mixed := TMpStructType.Create('Mixed').Field('a', 'c').Field('b', 'i')
    .Field('c', 'b').Field('d', 'q').Field('e', 'H', 3)
    .Field('f', 'c', 5).Field('g', 'f');
  Nested_ := TMpStructType.Create('Nested').Field('n', 'h')
    .Field('p', Point).Field('q', Point, 2).Field('z', 'B');
  Either := TMpStructType.Create('Either', True).Field('i', 'I')
    .Field('b', 'B', 4).Field('h', 'h');
end;

procedure FreeTypes;
begin
  Point.Free;
  Mixed.Free;
  Nested_.Free;
  Either.Free;
end;

function TypeNamed(const Name: string): TMpStructType;
begin
  case Name of
    'Point': Result := Point;
    'Mixed': Result := Mixed;
    'Nested': Result := Nested_;
  else
    Result := Either;
  end;
end;

{ the structure of a value, and that of an element of an array }
function StructIn(O: TObject; const Path: TPickleValue;
  out First: Integer): TMpRawStruct;
begin
  First := 1;
  if O is TMpStruct then
    Exit(TMpStruct(O).Obj);
  if O is TMpRawStruct then
    Exit(TMpRawStruct(O));
  First := 2;
  if O is TMpStructArray then
    Result := TMpStructArray(O)[MpInt(Path.Items[1])]
  else
    Result := TMpRawStructArray(O)[MpInt(Path.Items[1])];
end;

{ the target with keyword arguments: directory, program, section }
procedure KwSection(const Args, Kwds: TPickleValue);
var
  A, Names: TPickleValue;
  I: Integer;
begin
  A := Args;
  Names := PickleList;
  Names.Items := Kwds.Keys;
  PickleListAppend(A, Names);
  for I := 0 to High(Kwds.DictValues) do
    PickleListAppend(A, Kwds.DictValues[I]);
  Section(A);
end;

{ the target of the processes: directory, program, section, names, values }
procedure Section(const Args: TPickleValue);
var
  I: Integer;
  R: TRes;
begin
  LogDir := MpText(Args.Items[0]);
  Current := TProgram.Create(MpText(Args.Items[1]));
  for I := 0 to High(Args.Items[3].Items) do
  begin
    R := Default(TRes);
    R.V := Args.Items[4 + I];
    if MpIsObj(R.V) then
      R.Obj := MpObj(R.V);
    R.Borrowed := True;
    Current.Put(MpText(Args.Items[3].Items[I]), R);
  end;
  Current.Run(MpText(Args.Items[2]));
end;

constructor TProgram.Create(const ASource: string);
begin
  inherited Create;
  FSource := ASource;
  FSteps := JsonParse(ASource);
end;

procedure TProgram.Log(const S: string);
var
  F: TFileStream;
  Name, Line: string;
begin
  { in a directory for the logs a colon would not do on Windows }
  Name := LogDir + DirectorySeparator +
    StringReplace(MpCurrentProcess.Name, ':', '+', [rfReplaceAll]);
  Line := S + #10;
  if FileExists(Name) then
    F := TFileStream.Create(Name, fmOpenWrite or fmShareDenyNone)
  else
    F := TFileStream.Create(Name, fmCreate or fmShareDenyNone);
  try
    F.Seek(0, soEnd);
    F.WriteBuffer(Line[1], Length(Line));
  finally
    F.Free;
  end;
end;

function TProgram.Find(const Name: string): Integer;
begin
  for Result := 0 to High(FVars) do
    if FVars[Result].Name = Name then
      Exit;
  Result := -1;
end;

function TProgram.VarOf(const Name: string): Integer;
begin
  Result := Find(Name);
  if Result < 0 then
    raise EPyKeyError.Create('''' + Name + '''');
end;

procedure TProgram.Put(const Name: string; const R: TRes);
var
  I: Integer;
  Old: TVar;
begin
  I := Find(Name);
  if I < 0 then
  begin
    I := Length(FVars);
    SetLength(FVars, I + 1);
    FVars[I].Borrowed := True;
    FVars[I].Name := Name;
  end;
  Old := FVars[I];
  FVars[I].V := R.V;
  FVars[I].Obj := R.Obj;
  FVars[I].Borrowed := R.Borrowed;
  if not Old.Borrowed then
    Old.Obj.Free;
end;

procedure TProgram.FreeVar(I: Integer);
var
  Old: TVar;
begin
  Old := FVars[I];
  Delete(FVars, I, 1);
  if not Old.Borrowed then
    Old.Obj.Free;
end;

procedure TProgram.FreeVars;
begin
  while FVars <> nil do
    FreeVar(High(FVars));
end;

{ UTF-8 to the bytes of Latin-1 }
function Latin1(const S: string): RawByteString;
var
  U: UnicodeString;
  I: Integer;
begin
  U := UTF8Decode(S);
  Result := '';
  SetLength(Result, Length(U));
  for I := 1 to Length(U) do
    Result[I] := Chr(Ord(U[I]) and $FF);
end;

function TProgram.Value(const J: TJsonValue): TPickleValue;
var
  I: Integer;
  K, V: TPickleValue;
begin
  Result := PickleNone;
  case J.Kind of
    jkBool: Result := PickleBool(J.BoolValue);
    jkNumber:
      if J.IsInt then
        Result := PickleInt(J.IntValue)
      else
        Result := PickleFloat(J.NumberValue);
    jkString: Result := PickleStr(J.StringValue);
    jkArray:
      begin
        Result := PickleList;
        for I := 0 to High(J.Items) do
          PickleListAppend(Result, Value(J.Items[I]));
      end;
    jkObject:
      case J.Keys[0] of
        't':
          begin
            Result := PickleTuple;
            for I := 0 to High(J.Values[0].Items) do
              PickleListAppend(Result, Value(J.Values[0].Items[I]));
          end;
        'b': Result := MpBytes(Latin1(J.Values[0].StringValue));
        'i': Result := PickleBigInt(BigFromString(
            J.Values[0].StringValue));
        'd':
          begin
            Result := PickleDict;
            for I := 0 to High(J.Values[0].Items) do
            begin
              K := Value(J.Values[0].Items[I].Items[0]);
              V := Value(J.Values[0].Items[I].Items[1]);
              PickleDictSet(Result, K, V);
            end;
          end;
        'v': Result := FVars[VarOf(J.Values[0].StringValue)].V;
      end;
  end;
end;

procedure TProgram.OnValue(const V: TPickleValue);
begin
  Log('callback ' + MpRepr(V));
end;

procedure TProgram.OnError(E: Exception);
begin
  Log('error ' + MpExcRepr(E));
end;

{ the last line of the traceback in a RemoteError }
function LastLine(const S: string): string;
var
  L: TStringList;
  I, J: Integer;
begin
  L := TStringList.Create;
  L.Text := S;
  Result := '';
  for I := 0 to L.Count - 1 do
    for J := 1 to Length(L[I]) do
      if L[I][J] <> '-' then
      begin
        Result := L[I];
        Break;
      end;
  L.Free;
end;

procedure TProgram.Step(const S: TJsonValue);
var
  Op, Target, T: string;
  A: TJsonValue;
  I, J: Integer;
  Free_: Boolean;
  R: TRes;
begin
  Op := S.Items[0].StringValue;
  A := S;
  A.Items := Copy(S.Items, 1, Length(S.Items));
  if Op = 'repeat' then
  begin
    for I := 1 to A.Items[0].IntValue do
      for J := 0 to High(A.Items[1].Items) do
        Step(A.Items[1].Items[J]);
    Exit;
  end;
  if Op = 'until' then
  begin
    T := MpRepr(Value(A.Items[1]));
    Op := A.Items[0].StringValue;
    A.Items := nil;
    while MpRepr(Call(Op, A).V) <> T do
      Sleep(10);
    Exit;
  end;
  Free_ := Op[1] = '!';
  if Free_ then
    Delete(Op, 1, 1);
  Target := '';
  I := Pos('=', Op);
  if I > 0 then
  begin
    Target := Copy(Op, 1, I - 1);
    Delete(Op, 1, I);
  end;
  try
    R := Call(Op, A);
    if Target = '' then
    begin
      if R.IsText then
        T := R.V.StringValue
      else
        T := MpRepr(R.V);
      Log(Op + ': ' + T);
      if (R.Obj <> nil) and not R.Borrowed then
        R.Obj.Free;
    end
    else if Pos(',', Target) = 0 then
      Put(Target, R);
    { Pipe puts its variables itself }
  except
    on E: Exception do
    begin
      if Free_ or (E is EMpSystemExit) then
        raise;
      if E is EMpRemoteError then
        T := 'RemoteError ' + LastLine(E.Message)
      else
        T := MpExcRepr(E);
      Log(Op + ': ' + T);
    end;
  end;
end;

procedure TProgram.Run(const Name: string);
var
  L: TJsonValue;
  I: Integer;
begin
  L := JsonGet(FSteps, Name);
  for I := 0 to High(L.Items) do
    Step(L.Items[I]);
end;

{ ---- results ---- }

function None: TRes;
begin
  Result := Default(TRes);
  Result.V := PickleNone;
end;

function Val(const V: TPickleValue): TRes;
begin
  Result := Default(TRes);
  Result.V := V;
  if MpIsObj(V) then
    Result.Obj := MpObj(V);
end;

function Bool(B: Boolean): TRes;
begin
  Result := Val(PickleBool(B));
end;

function Int(N: Int64): TRes;
begin
  Result := Val(PickleInt(N));
end;

function Str(const S: string): TRes;
begin
  Result := Val(PickleStr(S));
end;

function Text_(const S: string): TRes;
begin
  Result := Str(S);
  Result.IsText := True;
end;

{ a new object }
function Obj_(O: TObject): TRes;
begin
  Result := Default(TRes);
  Result.Obj := O;
  if O is TMpObject then
    Result.V := MpRef(TMpObject(O));
end;

{ None or left out is Default_ }
function FloatArg(const Args: TPickleValue; I: Integer;
  Default_: Double = MP_NONE): Double;
begin
  Result := Default_;
  if Arg(Args, I).Kind <> pkNone then
    Result := MpFloat(Arg(Args, I));
end;

function IntArg(const Args: TPickleValue; I: Integer;
  Default_: Int64): Int64;
begin
  Result := Default_;
  if Arg(Args, I).Kind <> pkNone then
    Result := MpInt(Arg(Args, I));
end;

function BoolArg(const Args: TPickleValue; I: Integer;
  Default_: Boolean = True): Boolean;
begin
  Result := Default_;
  if I < Length(Args.Items) then
    Result := Args.Items[I].BoolValue;
end;

function TextArg(const Args: TPickleValue; I: Integer): string;
begin
  Result := '';
  if Arg(Args, I).Kind <> pkNone then
    Result := MpText(Arg(Args, I));
end;

function SortedText(const V: TPickleValue): TPickleValue;
var
  I, J: Integer;
  T: TPickleValue;
begin
  Result := V;
  Result.Items := Copy(V.Items);
  for I := 1 to High(Result.Items) do
    for J := I downto 1 do
      if MpLess(Result.Items[J], Result.Items[J - 1]) then
      begin
        T := Result.Items[J];
        Result.Items[J] := Result.Items[J - 1];
        Result.Items[J - 1] := T;
      end;
end;

{ ---- calls ---- }

function TProgram.Call(const Op: string; const A: TJsonValue): TRes;
var
  I: Integer;
  O: TObject;
  Name, How: string;
begin
  I := Pos('[', Op);
  if I > 0 then
  begin
    Name := Copy(Op, 1, I - 1);
    How := Copy(Op, I + 1, MaxInt);
    I := VarOf(Name);
    Exit(Item(FVars[I].Obj, FVars[I].V, Value(A), How));
  end;
  I := Pos('.', Op);
  if I = 0 then
    Exit(Func(Op, A));
  Name := Copy(Op, 1, I - 1);
  How := Copy(Op, I + 1, MaxInt);
  O := FVars[VarOf(Name)].Obj;
  if (O is TMpPool) and (A.Items <> nil) then
    Result := PoolMethod(TMpPool(O), How, A)
  else if (O is TMpPoolProxy) and (A.Items <> nil) then
    Result := PoolProxyMethod(TMpPoolProxy(O), How, A)
  else
    Result := Method(O, How, Value(A));
end;

function TProgram.PoolProxyMethod(P: TMpPoolProxy; const Name: string;
  const A: TJsonValue): TRes;
var
  F: TMpFunc;
  Args, Kwds: TPickleValue;
  Chunk: Int64;
begin
  Args := Value(A.Items[1]);
  if A.Items[0].StringValue = 'kw' then
  begin
    Kwds := Value(A.Items[2]);
    if Name = 'apply' then
      Exit(Val(P.Apply(@KwOf, Args, Kwds)));
    Exit(Obj_(P.ApplyAsync(@KwOf, Args, Kwds)));
  end;
  F := FuncOf(A.Items[0].StringValue);
  Chunk := 0;
  if Length(A.Items) > 2 then
    Chunk := A.Items[2].IntValue;
  case Name of
    'apply': Result := Val(P.Apply(F, Args));
    'map': Result := Val(P.Map(F, Args, Chunk));
    'starmap': Result := Val(P.StarMap(F, Args, Chunk));
    'apply_async': Result := Obj_(P.ApplyAsync(F, Args));
    'map_async': Result := Obj_(P.MapAsync(F, Args, Chunk));
    'starmap_async': Result := Obj_(P.StarMapAsync(F, Args, Chunk));
    'imap': Result := Obj_(P.IMap(F, Args, Max(Chunk, 1)));
    'imap_unordered':
      Result := Obj_(P.IMapUnordered(F, Args, Max(Chunk, 1)));
  end;
end;

function TProgram.Field(O: TObject; const Path, X: TPickleValue;
  Store: Boolean): TPickleValue;
var
  S, Next: TMpRawStruct;
  Owned: Boolean;
  I, N: Integer;
  Name: string;
  T: TPickleValue;
begin
  S := StructIn(O, Path, I);
  Owned := False;
  Result := PickleNone;
  try
    while I <= High(Path.Items) do
    begin
      Name := Path.Items[I].StringValue;
      Inc(I);
      if I > High(Path.Items) then
      begin
        if Store then
          S[Name] := X
        else
          Result := S[Name];
        Exit;
      end;
      N := 0;
      if Path.Items[I].Kind = pkInt then
      begin
        N := MpInt(Path.Items[I]);
        Inc(I);
        if I > High(Path.Items) then
        begin
          T := S[Name];
          Exit(T.Items[N]);
        end;
      end;
      Next := S.Part(Name, N);
      if Owned then
        S.Free;
      S := Next;
      Owned := True;
    end;
    { the whole }
    Result := PickleTuple;
    for I := 0 to High(S.StructType.FieldNames) do
      PickleListAppend(Result, S[S.StructType.FieldNames[I]]);
  finally
    if Owned then
      S.Free;
  end;
end;

function TProgram.PoolMethod(P: TMpPool; const Name: string;
  const A: TJsonValue): TRes;
var
  F: TMpFunc;
  Args: TPickleValue;
  Kwds: TPickleValue;
  Chunk: Int64;
begin
  if A.Items[0].StringValue = 'kw' then
  begin
    Args := Value(A.Items[1]);
    Kwds := Value(A.Items[2]);
    if Name = 'apply' then
      Exit(Val(P.Apply(@KwOf, Args, Kwds)));
    Exit(Obj_(P.ApplyAsync(@KwOf, Args, Kwds)));
  end;
  F := FuncOf(A.Items[0].StringValue);
  Args := PickleTuple;
  if Length(A.Items) > 1 then
    Args := Value(A.Items[1]);
  Chunk := 0;
  if (Length(A.Items) > 2) and (A.Items[2].Kind <> jkNull) then
  begin
    Chunk := A.Items[2].IntValue;
  end;
  case Name of
    'apply': Result := Val(P.Apply(F, Args));
    'map': Result := Val(P.Map(F, Args, Chunk));
    'starmap': Result := Val(P.StarMap(F, Args, Chunk));
    'apply_async': Result := Obj_(P.ApplyAsync(F, Args));
    'map_async': Result := Obj_(P.MapAsync(F, Args, Chunk));
    'starmap_async': Result := Obj_(P.StarMapAsync(F, Args, Chunk));
    'imap', 'imap_unordered':
      begin
        if Length(A.Items) < 3 then
          Chunk := 1;
        if Name = 'imap' then
          Result := Obj_(P.IMap(F, Args, Chunk))
        else
          Result := Obj_(P.IMapUnordered(F, Args, Chunk));
      end;
  else
    raise EProgram.Create('pool.' + Name);
  end;
end;

{ obj[..], and with How '!' or '~' setting and deleting; ':' for slices }
function TProgram.Item(Obj: TObject; const V, Args: TPickleValue;
  const How: string): TRes;
var
  Slice: Boolean;
  A, B, C, I: Int64;
  X: TPickleValue;
begin
  Result := None;
  Slice := How[1] = ':';
  A := 0;
  B := 0;
  C := 1;
  I := 0;
  X := PickleNone;
  if Slice then
  begin
    A := IntArg(Args, 0, MP_DEFAULT);
    B := IntArg(Args, 1, MP_DEFAULT);
    C := IntArg(Args, 2, 1);
    X := Arg(Args, 3);
  end
  else
    X := Arg(Args, 1);
  if Obj is TMpDictProxy then
  begin
    case How[Length(How)] of
      '!': TMpDictProxy(Obj)[Args.Items[0]] := X;
      '~': TMpDictProxy(Obj).Delete(Args.Items[0]);
    else
      Result := Val(TMpDictProxy(Obj)[Args.Items[0]]);
    end;
    Exit;
  end;
  if not Slice then
  begin
    { an index that is not an integer can only be given to Call }
    if (Obj is TMpListProxy) and not (Args.Items[0].Kind in
      [pkInt, pkBool]) then
      Exit(Val(TMpProxy(Obj).Call('__getitem__', [@Args.Items[0]])));
    I := MpInt(Args.Items[0]);
  end;
  if Obj is TMpListProxy then
    case How of
      ']': Result := Val(TMpListProxy(Obj)[I]);
      ']!': TMpListProxy(Obj)[I] := X;
      ']~': TMpListProxy(Obj).Delete(I);
      ':]': Result := Val(TMpListProxy(Obj).Slice(A, B, C));
      ':]!': TMpListProxy(Obj).SetSlice(A, B, C, X);
      ':]~': TMpListProxy(Obj).DeleteSlice(A, B, C);
    end
  else if Obj is TMpArrayProxy then
    case How of
      ']': Result := Val(TMpArrayProxy(Obj)[I]);
      ']!': TMpArrayProxy(Obj)[I] := X;
    end
  else if Obj is TMpArray then
    case How of
      ']': Result := Val(TMpArray(Obj)[I]);
      ']!': TMpArray(Obj)[I] := X;
      ':]': Result := Val(TMpArray(Obj).Slice(A, B, C));
      ':]!': TMpArray(Obj).SetSlice(A, B, C, X);
    end
  else if Obj is TMpRawArray then
    case How of
      ']': Result := Val(TMpRawArray(Obj)[I]);
      ']!': TMpRawArray(Obj)[I] := X;
      ':]': Result := Val(TMpRawArray(Obj).Slice(A, B, C));
      ':]!': TMpRawArray(Obj).SetSlice(A, B, C, X);
    end
  else if Obj is TMpShareableList then
    case How of
      ']': Result := Val(TMpShareableList(Obj)[I]);
      ']!': TMpShareableList(Obj)[I] := X;
    end
  else
    raise EProgram.Create('item of ' + MpRepr(V));
end;

procedure KillMe;
begin
  {$IFDEF UNIX}
  fpKill(fpGetPid, SIGKILL);
  {$ENDIF}
end;

function TProgram.Func(const Op: string; const A: TJsonValue): TRes;
var
  Args, V: TPickleValue;
  O: TObject;
  P, Q: TMpConnection;
  M: TMpManager;
  D: TMpDaemon;
  Children: TMpProcessArray;
  Objs: array of TObject;
  Ready: TMpObjects;
  I, J, Limit: Integer;
  Waited: TMpValue;
  WaitedProxy: TMpValueProxy;
  L: TMpSemLock;
  C: TMpProc;
  Data: TByteArray;
  S, U: TPySocket;

  function Named(K: Integer): TObject;
  begin
    Result := FVars[VarOf(A.Items[K].StringValue)].Obj;
  end;

  function Reached: Boolean;
  begin
    if Waited <> nil then
      Result := Waited.AsInt >= Limit
    else
      Result := MpInt(WaitedProxy.Value) >= Limit;
  end;

  function Character: Char;
  begin
    Result := A.Items[0].StringValue[1];
  end;

begin
  Args := PickleNone;
  if Op <> 'callback' then
    Args := Value(A);
  Result := None;
  case Op of
    'Process':
      begin
        V := PickleTuple;
        PickleListAppend(V, PickleStr(LogDir));
        PickleListAppend(V, PickleStr(FSource));
        PickleListAppend(V, Args.Items[0]);
        if Length(Args.Items) < 2 then
          PickleListAppend(V, PickleList)
        else
          PickleListAppend(V, Args.Items[1]);
        for I := 0 to High(V.Items[3].Items) do
          PickleListAppend(V, FVars[VarOf(MpText(V.Items[3].Items[I]))].V);
        D := mdInherit;
        if Arg(Args, 3).Kind = pkBool then
          if Arg(Args, 3).BoolValue then
            D := mdTrue
          else
            D := mdFalse;
        Result := Obj_(TMpProcess.CreateTuple(@Section, V,
          TextArg(Args, 2), D));
      end;
    'KwProcess':
      Result := Obj_(TMpProcess.Create(@KwSection, MpArgs([LogDir, FSource,
        @Args.Items[0]]), Args.Items[1]));
    'argv': Result := Str(MpArgv[3]);
    'SocketPair':
      begin
        SocketX.SocketPair(S, U);
        Put('s', Obj_(TMpSocket.Create(S, True)));
        Put('u', Obj_(TMpSocket.Create(U, True)));
      end;
    'send_handle':
      MpSendHandle(TMpConnection(Named(0)), TMpConnection(Named(1)).Fileno,
        TMpProcess(Named(2)).Pid);
    'recv_handle':
      Result := Obj_(TMpStreamConnection.Create(MpRecvHandle(
        TMpConnection(Named(0)))));
    'stopsharer': MpStopSharer;
    'kill': KillMe;
    'ManagerPool':
      if Arg(Args, 2).Kind = pkNone then
        Result := Obj_(TMpManager(Named(0)).NewPool(MpInt(Args.Items[1]),
          nil, [], IntArg(Args, 4, 0)))
      else
        Result := Obj_(TMpManager(Named(0)).NewPool(MpInt(Args.Items[1]),
          InitOf(TextArg(Args, 2)), [@Args.Items[3].Items[0]],
          IntArg(Args, 4, 0)));
    'SharedMemoryManager':
      begin
        M := TMpSharedMemoryManager.Create(PickleNone);
        if BoolArg(Args, 0) then
          M.Start;
        Result := Obj_(M);
      end;
    'segments':
      Result := Int(Length(TMpSharedMemoryManager(Named(0)).ListSegments));
    'release': TMpSharedMemoryManager(Named(0)).ReleaseSegment(
        TextArg(Args, 1));
    'Struct':
      begin
        V := Args.Items[2];
        if MpText(Args.Items[0]) = 'Value' then
          Result := Obj_(TMpStruct.Create(TypeNamed(MpText(Args.Items[1])),
            []))
        else
          Result := Obj_(TMpRawStruct.Create(TypeNamed(
            MpText(Args.Items[1])), []));
        try
          if Result.Obj is TMpStruct then
            TMpStruct(Result.Obj).Obj.Assign(V)
          else
            TMpRawStruct(Result.Obj).Assign(V);
        except
          Result.Obj.Free;
          raise;
        end;
      end;
    'StructArray':
      if Args.Items[2].Kind = pkInt then
        Result := Obj_(TMpRawStructArray.Create(TypeNamed(
          MpText(Args.Items[1])), MpInt(Args.Items[2])))
      else if MpText(Args.Items[0]) = 'Array' then
        Result := Obj_(TMpStructArray.Create(TypeNamed(
          MpText(Args.Items[1])), Args.Items[2]))
      else
        Result := Obj_(TMpRawStructArray.Create(TypeNamed(
          MpText(Args.Items[1])), Args.Items[2]));
    'sizeof':
      with TypeNamed(MpText(Args.Items[0])) do
        Result := Val(MpArgs([Size, Alignment]));
    'field': Result := Val(Field(Named(0), Args, PickleNone, False));
    'setfield':
      begin
        V := PickleList;
        for I := 1 to High(Args.Items) do
          PickleListAppend(V, Args.Items[I]);
        Field(Named(1), V, Args.Items[0], True);
      end;
    'structs':
      begin
        V := PickleList;
        O := Named(0);
        if O is TMpStructArray then
          O := TMpStructArray(O).Obj;
        for I := 0 to TMpRawStructArray(O).Len - 1 do
          PickleListAppend(V, Field(TMpRawStructArray(O)[I], Args,
            PickleNone, False));
        Result := Val(V);
      end;
    'structcopy': Result := Obj_(MpCopyRaw(TMpRaw(Named(0))));
    'Pipe':
      begin
        MpPipe(P, Q, BoolArg(Args, 0));
        { the names are those of the program: a, b or c, d or r, w }
        if not BoolArg(Args, 0) then
        begin
          Put('r', Obj_(P));
          Put('w', Obj_(Q));
        end
        else if Find('a') < 0 then
        begin
          Put('a', Obj_(P));
          Put('b', Obj_(Q));
        end
        else
        begin
          Put('c', Obj_(P));
          Put('d', Obj_(Q));
        end;
      end;
    'Queue': Result := Obj_(TMpQueue.Create(IntArg(Args, 0, 0)));
    'JoinableQueue':
      Result := Obj_(TMpJoinableQueue.Create(IntArg(Args, 0, 0)));
    'SimpleQueue': Result := Obj_(TMpSimpleQueue.Create);
    'Lock': Result := Obj_(TMpLock.Create);
    'RLock': Result := Obj_(TMpRLock.Create);
    'Semaphore': Result := Obj_(TMpSemaphore.Create(IntArg(Args, 0, 1)));
    'BoundedSemaphore':
      Result := Obj_(TMpBoundedSemaphore.Create(IntArg(Args, 0, 1)));
    'Event': Result := Obj_(TMpEvent.Create);
    'Condition':
      begin
        L := nil;
        if A.Items <> nil then
          L := TMpSemLock(Named(0));
        Result := Obj_(TMpCondition.Create(L));
      end;
    'Barrier':
      begin
        C := nil;
        if BoolArg(Args, 2, False) then
          C := @Action;
        Result := Obj_(TMpBarrier.Create(MpInt(Args.Items[0]), C,
          FloatArg(Args, 1)));
      end;
    'Value': Result := Obj_(TMpValue.Create(Character, Args.Items[1]));
    'Array': Result := Obj_(TMpArray.Create(Character, Args.Items[1]));
    'RawValue':
      Result := Obj_(TMpRawValue.Create(Character, Args.Items[1]));
    'RawArray':
      Result := Obj_(TMpRawArray.Create(Character, Args.Items[1]));
    'SharedMemory': Result := Obj_(TMpSharedMemory.Create(
        TextArg(Args, 0), Args.Items[1].BoolValue, MpInt(Args.Items[2])));
    'ShareableList':
      if Args.Items[0].Kind = pkNone then
        Result := Obj_(TMpShareableList.Create(TextArg(Args, 1)))
      else
        Result := Obj_(TMpShareableList.Create(Args.Items[0],
          TextArg(Args, 1)));
    'Pool':
      if (Length(Args.Items) < 2) or (Args.Items[2].Items = nil) then
        Result := Obj_(TMpPool.Create(MpInt(Args.Items[0]), nil, [],
          IntArg(Args, 3, 0)))
      else
        Result := Obj_(TMpPool.Create(MpInt(Args.Items[0]),
          InitOf(TextArg(Args, 1)), [@Args.Items[2].Items[0]],
          IntArg(Args, 3, 0)));
    'ThreadPool':
      if Length(Args.Items) < 2 then
        Result := Obj_(TMpThreadPool.Create(MpInt(Args.Items[0])))
      else
        Result := Obj_(TMpThreadPool.Create(MpInt(Args.Items[0]),
          InitOf(TextArg(Args, 1)), [@Args.Items[2].Items[0]]));
    'Manager':
      begin
        V := Arg(Args, 3);
        if V.Kind = pkNone then
          V := PickleStr('pickle');
        M := TMpManager.Create(Arg(Args, 0), TextArg(Args, 1), nil, 1.0,
          MpText(V));
        try
          if Arg(Args, 2).Kind = pkStr then
            M.Start(InitOf(TextArg(Args, 2)), [5])
          else if Arg(Args, 2).Kind = pkNone then
            M.Start;
        except
          M.Free;
          raise;
        end;
        Result := Obj_(M);
      end;
    'Listener':
      begin
        Result := Obj_(TMpListener.Create(Arg(Args, 0), '', 1,
          TextArg(Args, 1)));
        Result.V := PickleStr('<multiprocessing.connection.Listener ' +
          'object at 0x1>');
        Result.IsText := True;
      end;
    'Client':
      Result := Obj_(MpClient(Args.Items[0], '', TextArg(Args, 1)));
    'bytes': Result := Val(MpBytes(TMpSharedMemory(Named(0)).ReadBytes(
        MpInt(Args.Items[1]), MpInt(Args.Items[2]))));
    'write': TMpSharedMemory(Named(0)).WriteBytes(MpInt(Args.Items[1]),
        MpText(Args.Items[2]));
    'method': Result := Str(MpGetStartMethod);
    'current': Result := Val(MpArgs([MpCurrentProcess.Name,
        MpCurrentProcess.Daemon]));
    'parent':
      if MpParentProcess <> nil then
        Result := Val(MpArgs([MpParentProcess.Name,
          MpParentProcess.IsAlive]));
    'children':
      begin
        Children := MpActiveChildren;
        V := PickleList;
        for I := 0 to High(Children) do
          PickleListAppend(V, PickleStr(Children[I].Name));
        Result := Val(SortedText(V));
      end;
    'wait':
      begin
        Objs := nil;
        SetLength(Objs, Length(Args.Items[0].Items));
        for I := 0 to High(Objs) do
          Objs[I] := FVars[VarOf(MpText(Args.Items[0].Items[I]))].Obj;
        Ready := MpWait(Objs, FloatArg(Args, 1));
        V := PickleList;
        for I := 0 to High(Objs) do
          for J := 0 to High(Ready) do
            if Ready[J] = Objs[I] then
              PickleListAppend(V, Args.Items[0].Items[I]);
        Result := Val(V);
      end;
    'waitfor':
      begin
        Limit := MpInt(Args.Items[2]);
        Waited := nil;
        WaitedProxy := nil;
        if Named(1) is TMpValue then
          Waited := TMpValue(Named(1))
        else
          WaitedProxy := TMpValueProxy(Named(1));
        O := Named(0);
        if O is TMpCondition then
          Result := Bool(TMpCondition(O).WaitFor(@Reached,
            FloatArg(Args, 3)))
        else
          Result := Bool(TMpConditionProxy(O).WaitFor(@Reached,
            FloatArg(Args, 3)));
      end;
    'sleep': Sleep(Round(MpFloat(Args.Items[0]) * 1000));
    'raise':
      case MpText(Args.Items[0]) of
        'ValueError': raise EPyValueError.Create(TextArg(Args, 1));
        'KeyError': raise EPyKeyError.Create(MpRepr(Args.Items[1]));
        'RuntimeError': raise EPyRuntimeError.Create('');
        'OSError': raise PyOSErrorText(MpInt(Args.Items[1]),
            TextArg(Args, 2));
      end;
    'exit':
      if Args.Items = nil then
        MpExit
      else if Args.Items[0].Kind = pkStr then
        MpExit(MpText(Args.Items[0]))
      else
        MpExit(MpInt(Args.Items[0]));
    'log':
      begin
        Args.Kind := pkList;
        Result := Val(Args);
      end;
    'repr':
      begin
        O := Named(0);
        if O is TMpPool then
          Result := Text_(TMpPool(O).Repr)
        else
          Result := Text_(TMpObject(O).Repr);
      end;
    'str': Result := Str(TMpProxy(Named(0)).Str);
    'len':
      begin
        O := Named(0);
        if O is TMpListProxy then
          Result := Int(TMpListProxy(O).Len)
        else if O is TMpDictProxy then
          Result := Int(TMpDictProxy(O).Len)
        else if O is TMpArrayProxy then
          Result := Int(TMpArrayProxy(O).Len)
        else if O is TMpArray then
          Result := Int(TMpArray(O).Len)
        else if O is TMpStructArray then
          Result := Int(TMpStructArray(O).Len)
        else if O is TMpRawStructArray then
          Result := Int(TMpRawStructArray(O).Len)
        else if O is TMpShareableList then
          Result := Int(TMpShareableList(O).Len)
        else
        begin
          V := FVars[VarOf(A.Items[0].StringValue)].V;
          Result := Int(Length(V.Items) + Length(V.StringValue) +
            Length(V.DataValue));
        end;
      end;
    'in':
      begin
        O := Named(1);
        if O is TMpDictProxy then
          Result := Bool(TMpDictProxy(O).Contains(Args.Items[0]))
        else
          Result := Bool(TMpListProxy(O).Contains(Args.Items[0]));
      end;
    'list':
      begin
        O := Named(0);
        V := PickleList;
        if O is TMpDictProxy then
        begin
          O := TMpDictProxy(O).Iterate;
          try
            while TMpIteratorProxy(O).Next(Args) do
              PickleListAppend(V, Args);
          finally
            O.Free;
          end;
        end
        else if O is TMpArray then
          for I := 0 to TMpArray(O).Len - 1 do
            PickleListAppend(V, TMpArray(O)[I])
        else if O is TMpRawArray then
          for I := 0 to TMpRawArray(O).Len - 1 do
            PickleListAppend(V, TMpRawArray(O)[I])
        else
          V := TMpShareableList(O).AsList;
        Result := Val(V);
      end;
    'all', 'sorted':
      begin
        O := Named(0);
        V := PickleList;
        try
          if O is TMpIteratorProxy then
            while TMpIteratorProxy(O).Next(Args) do
              PickleListAppend(V, Args)
          else
            while TMpIMapIterator(O).Next(Args) do
              PickleListAppend(V, Args);
        except
          on E: Exception do
            PickleListAppend(V, PickleStr(MpExcRepr(E)));
        end;
        if Op = 'sorted' then
          V := SortedText(V);
        Result := Val(V);
      end;
    'free':
      for I := 0 to High(A.Items) do
        FreeVar(VarOf(A.Items[I].StringValue));
    'dumps':
      begin
        V := PickleNone;
        V.Kind := pkBytes;
        V.DataValue := MpDumps(Args.Items[0]);
        Result := Val(V);
      end;
    'loads':
      begin
        Data := Args.Items[0].DataValue;
        Result := Val(MpLoads(Data));
      end;
    'add':
      begin
        O := Named(0);
        TMpValue(O).Acquire;
        try
          if TMpValue(O).Obj.TypeCode = 'd' then
            TMpValue(O).AsFloat := TMpValue(O).AsFloat +
              MpFloat(Args.Items[1])
          else
            TMpValue(O).AsInt := TMpValue(O).AsInt + MpInt(Args.Items[1]);
        finally
          TMpValue(O).Release;
        end;
      end;
    'sum': TMpValueProxy(Named(1)).Value :=
        PickleInt(MpInt(FVars[VarOf(A.Items[0].StringValue)].V) + 1);
    'distinct':
      begin
        V := SortedText(FVars[VarOf(A.Items[0].StringValue)].V);
        J := Ord(V.Items <> nil);
        for I := 1 to High(V.Items) do
          if not MpEqual(V.Items[I], V.Items[I - 1]) then
            Inc(J);
        Result := Int(J);
      end;
    'callback':
      begin
        O := Named(0);
        V := Value(A.Items[2]);
        if Length(A.Items) < 4 then
          O := TMpPool(O).ApplyAsync(FuncOf(A.Items[1].StringValue), V,
            @OnValue, @OnError)
        else
          O := TMpPool(O).MapAsync(FuncOf(A.Items[1].StringValue), V,
            A.Items[3].IntValue, @OnValue, @OnError);
        try
          TMpAsyncResult(O).Wait;
          Sleep(50);
          Result := Bool(TMpAsyncResult(O).Successful);
        finally
          O.Free;
        end;
      end;
  else
    raise EProgram.Create('function ' + Op);
  end;
end;

{ ---- methods ---- }

function ConnectionMethod(C: TMpConnection; const Name: string;
  const Args: TPickleValue): TRes;
var
  V: TPickleValue;
begin
  Result := None;
  case Name of
    'readable': Result := Bool(C.Readable);
    'writable': Result := Bool(C.Writable);
    'closed': Result := Bool(C.Closed);
    'fileno': Result := Int(C.Fileno);
    'close': C.Close;
    'send': C.Send(Args.Items[0]);
    'recv': Result := Val(C.Recv);
    'poll':
      if Args.Items = nil then
        Result := Bool(C.Poll)
      else
        Result := Bool(C.Poll(FloatArg(Args, 0)));
    'send_bytes':
      case Length(Args.Items) of
        1: C.SendBytes(MpText(Args.Items[0]));
        2: C.SendBytes(Args.Items[0].DataValue, MpInt(Args.Items[1]));
      else
        C.SendBytes(Args.Items[0].DataValue, MpInt(Args.Items[1]),
          MpInt(Args.Items[2]));
      end;
    'recv_bytes':
      begin
        V := PickleNone;
        V.Kind := pkBytes;
        if Args.Items = nil then
          V.DataValue := C.RecvBytes
        else
          V.DataValue := C.RecvBytes(MpInt(Args.Items[0]));
        Result := Val(V);
      end;
  else
    raise EProgram.Create('connection.' + Name);
  end;
end;

function ProcessMethod(P: TMpProcess; const Name: string;
  const Args: TPickleValue): TRes;
var
  Code: Integer;
begin
  Result := None;
  case Name of
    'start': P.Start;
    'join': P.Join(FloatArg(Args, 0));
    'terminate': P.Terminate;
    'kill': P.Kill;
    'close': P.Close;
    'is_alive': Result := Bool(P.IsAlive);
    'name': Result := Str(P.Name);
    'name!': P.Name := MpText(Args.Items[0]);
    'daemon': Result := Bool(P.Daemon);
    'daemon!': P.Daemon := Args.Items[0].BoolValue;
    'pid':
      if P.Pid <> 0 then
        Result := Int(P.Pid);
    'sentinel': Result := Int(P.Sentinel);
    'exitcode':
      if P.GetExitCode(Code) then
        Result := Int(Code);
  else
    raise EProgram.Create('process.' + Name);
  end;
end;

function QueueMethod(Q: TMpQueue; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  case Name of
    'put': Q.Put(Args.Items[0], BoolArg(Args, 1), FloatArg(Args, 2));
    'put_nowait': Q.PutNowait(Args.Items[0]);
    'get': Result := Val(Q.Get(BoolArg(Args, 0), FloatArg(Args, 1)));
    'get_nowait': Result := Val(Q.GetNowait);
    'qsize': Result := Int(Q.QSize);
    'empty': Result := Bool(Q.Empty);
    'full': Result := Bool(Q.Full);
    'close': Q.Close;
    'join_thread': Q.JoinThread;
    'cancel_join_thread': Q.CancelJoinThread;
    'task_done': (Q as TMpJoinableQueue).TaskDone;
    'join': (Q as TMpJoinableQueue).Join;
  else
    raise EProgram.Create('queue.' + Name);
  end;
end;

{ locks, events and so on }
function SyncMethod(O: TObject; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  if O is TMpSemLock then
    case Name of
      'acquire': Result := Bool(TMpSemLock(O).Acquire(BoolArg(Args, 0),
          FloatArg(Args, 1)));
      'release': TMpSemLock(O).Release;
    else
      raise EProgram.Create('lock.' + Name);
    end
  else if O is TMpCondition then
    case Name of
      'acquire': Result := Bool(TMpCondition(O).Acquire(BoolArg(Args, 0),
          FloatArg(Args, 1)));
      'release': TMpCondition(O).Release;
      'wait': Result := Bool(TMpCondition(O).Wait(FloatArg(Args, 0)));
      'notify': TMpCondition(O).Notify(IntArg(Args, 0, 1));
      'notify_all': TMpCondition(O).NotifyAll;
    else
      raise EProgram.Create('condition.' + Name);
    end
  else if O is TMpEvent then
    case Name of
      'is_set': Result := Bool(TMpEvent(O).IsSet);
      'set': TMpEvent(O).SetEvent;
      'clear': TMpEvent(O).Clear;
      'wait': Result := Bool(TMpEvent(O).Wait(FloatArg(Args, 0)));
    else
      raise EProgram.Create('event.' + Name);
    end
  else
    case Name of
      'wait': Result := Int(TMpBarrier(O).Wait(FloatArg(Args, 0)));
      'reset': TMpBarrier(O).Reset;
      'abort': TMpBarrier(O).Abort;
      'parties': Result := Int(TMpBarrier(O).Parties);
      'n_waiting': Result := Int(TMpBarrier(O).Waiting);
      'broken': Result := Bool(TMpBarrier(O).Broken);
    else
      raise EProgram.Create('barrier.' + Name);
    end;
end;

function SharedMethod(O: TObject; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  if (O is TMpStruct) and (Name <> 'acquire') and (Name <> 'release') then
  begin
    if Name[Length(Name)] = '!' then
      TMpStruct(O)[Copy(Name, 1, Length(Name) - 1)] := Args.Items[0]
    else
      Result := Val(TMpStruct(O)[Name]);
  end
  else if O is TMpRawStruct then
  begin
    if Name[Length(Name)] = '!' then
      TMpRawStruct(O)[Copy(Name, 1, Length(Name) - 1)] := Args.Items[0]
    else
      Result := Val(TMpRawStruct(O)[Name]);
  end
  else if (O is TMpSynchronized) and (Name = 'acquire') then
  begin
    TMpSynchronized(O).Acquire;
    Result := Bool(True);
  end
  else if (O is TMpSynchronized) and (Name = 'release') then
    TMpSynchronized(O).Release
  else if O is TMpValue then
    case Name of
      'value': Result := Val(TMpValue(O).Value);
      'value!': TMpValue(O).Value := Args.Items[0];
    end
  else if O is TMpRawValue then
    case Name of
      'value': Result := Val(TMpRawValue(O).Value);
      'value!': TMpRawValue(O).Value := Args.Items[0];
    end
  else if O is TMpArray then
    case Name of
      'value': Result := Val(TMpArray(O).Value);
      'value!': TMpArray(O).Value := Args.Items[0];
      'raw': Result := Val(TMpArray(O).Raw);
      'raw!': TMpArray(O).Raw := Args.Items[0];
    end
  else if O is TMpRawArray then
    case Name of
      'value': Result := Val(TMpRawArray(O).Value);
      'value!': TMpRawArray(O).Value := Args.Items[0];
      'raw': Result := Val(TMpRawArray(O).Raw);
      'raw!': TMpRawArray(O).Raw := Args.Items[0];
    end
  else if O is TMpSharedMemory then
    case Name of
      'name': Result := Str(TMpSharedMemory(O).Name);
      'close': TMpSharedMemory(O).Close;
      'unlink': TMpSharedMemory(O).Unlink;
    end
  else
    case Name of
      'format': Result := Str(TMpShareableList(O).Format);
      'count': Result := Int(TMpShareableList(O).CountOf(Args.Items[0]));
      'index': Result := Int(TMpShareableList(O).IndexOf(Args.Items[0]));
      'shm':
        begin
          Result := Obj_(TMpShareableList(O).Shm);
          Result.Borrowed := True;
        end;
    end;
end;

function ResultMethod(O: TObject; const Name: string;
  const Args: TPickleValue): TRes;
var
  V: TPickleValue;
begin
  Result := None;
  if O is TMpIMapIterator then
  begin
    Assert(Name = 'next');
    if not TMpIMapIterator(O).Next(V, FloatArg(Args, 0)) then
      raise EMpOtherError.CreateNamed('StopIteration', '');
    Exit(Val(V));
  end;
  case Name of
    'get': Result := Val(TMpAsyncResult(O).Get(FloatArg(Args, 0)));
    'wait': TMpAsyncResult(O).Wait(FloatArg(Args, 0));
    'ready': Result := Bool(TMpAsyncResult(O).Ready);
    'successful': Result := Bool(TMpAsyncResult(O).Successful);
  end;
end;

function ManagerMethod(M: TMpManager; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  if M is TMpSharedMemoryManager then
    case Name of
      'SharedMemory': Exit(Obj_(TMpSharedMemoryManager(M).SharedMemory(
          MpInt(Args.Items[0]))));
      'ShareableList': Exit(Obj_(TMpSharedMemoryManager(M).ShareableList(
          Args.Items[0])));
    end;
  case Name of
    'start': M.Start;
    'connect': M.Connect;
    'shutdown': M.Shutdown;
    'get_server': Result := Obj_(M.GetServer);
    'address': Result := Val(M.Address);
    '_number_of_objects': Result := Int(M.NumberOfObjects);
    'list':
      if Args.Items = nil then
        Result := Obj_(M.NewList)
      else
        Result := Obj_(M.NewList(Args.Items[0]));
    'dict':
      if Args.Items = nil then
        Result := Obj_(M.NewDict)
      else
        Result := Obj_(M.NewDict(Args.Items[0]));
    'Namespace': Result := Obj_(M.NewNamespace);
    'Value': Result := Obj_(M.NewValue(Args.Items[0].StringValue[1],
        Args.Items[1]));
    'Array': Result := Obj_(M.NewArray(Args.Items[0].StringValue[1],
        Args.Items[1]));
    'Queue': Result := Obj_(M.NewQueue(IntArg(Args, 0, 0)));
    'JoinableQueue':
      Result := Obj_(M.NewJoinableQueue(IntArg(Args, 0, 0)));
    'Lock': Result := Obj_(M.NewLock);
    'RLock': Result := Obj_(M.NewRLock);
    'Semaphore': Result := Obj_(M.NewSemaphore(IntArg(Args, 0, 1)));
    'BoundedSemaphore':
      Result := Obj_(M.NewBoundedSemaphore(IntArg(Args, 0, 1)));
    'Event': Result := Obj_(M.NewEvent);
    'Condition': Result := Obj_(M.NewCondition);
    'Barrier': Result := Obj_(M.NewBarrier(MpInt(Args.Items[0])));
    'Pool': Result := Obj_(M.NewPool(MpInt(Args.Items[0])));
  else
    Result := Obj_(M.NewTuple(Name, Args, PickleDict));
  end;
end;

function ListMethod(L: TMpListProxy; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  case Name of
    'append': L.Append(Args.Items[0]);
    'extend': L.Extend(Args.Items[0]);
    'insert': L.Insert(MpInt(Args.Items[0]), Args.Items[1]);
    'pop': Result := Val(L.Pop(IntArg(Args, 0, -1)));
    'remove': L.Remove(Args.Items[0]);
    'index': Result := Int(L.IndexOf(Args.Items[0]));
    'count': Result := Int(L.CountOf(Args.Items[0]));
    'reverse': L.Reverse;
    'sort': L.Sort;
    '__add__': Result := Val(L.Add(Args.Items[0]));
    '__mul__': Result := Val(L.Mul(MpInt(Args.Items[0])));
    '__imul__':
      begin
        L.IMul(MpInt(Args.Items[0]));
        Result := Obj_(L);
        Result.Borrowed := True;
      end;
  else
    raise EProgram.Create('list.' + Name);
  end;
end;

function DictMethod(D: TMpDictProxy; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  case Name of
    'get':
      if Length(Args.Items) < 2 then
        Result := Val(D.Get(Args.Items[0]))
      else
        Result := Val(D.Get(Args.Items[0], Args.Items[1]));
    'pop':
      if Length(Args.Items) < 2 then
        Result := Val(D.Pop(Args.Items[0]))
      else
        Result := Val(D.Pop(Args.Items[0], Args.Items[1]));
    'popitem': Result := Val(D.PopItem);
    'setdefault': Result := Val(D.SetDefault(Args.Items[0],
        Arg(Args, 1)));
    'update': D.Update(Args.Items[0]);
    'clear': D.Clear;
    'copy': Result := Val(D.Copy);
    'keys': Result := Val(D.Keys);
    'values': Result := Val(D.Values);
    'items': Result := Val(D.Pairs);
  else
    raise EProgram.Create('dict.' + Name);
  end;
end;

function ProxyMethod(O: TObject; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  if O is TMpListProxy then
    Exit(ListMethod(TMpListProxy(O), Name, Args));
  if O is TMpDictProxy then
    Exit(DictMethod(TMpDictProxy(O), Name, Args));
  if O is TMpNamespaceProxy then
    if Name[Length(Name)] = '!' then
      TMpNamespaceProxy(O)[Copy(Name, 1, Length(Name) - 1)] :=
        Args.Items[0]
    else
      Result := Val(TMpNamespaceProxy(O)[Name])
  else if O is TMpValueProxy then
    case Name of
      'value', 'get': Result := Val(TMpValueProxy(O).Value);
      'value!', 'set': TMpValueProxy(O).Value := Args.Items[0];
    end
  else if O is TMpQueueProxy then
    case Name of
      'put': TMpQueueProxy(O).Put(Args.Items[0], BoolArg(Args, 1),
          FloatArg(Args, 2));
      'put_nowait': TMpQueueProxy(O).PutNowait(Args.Items[0]);
      'get': Result := Val(TMpQueueProxy(O).Get(BoolArg(Args, 0),
          FloatArg(Args, 1)));
      'get_nowait': Result := Val(TMpQueueProxy(O).GetNowait);
      'qsize': Result := Int(TMpQueueProxy(O).QSize);
      'empty': Result := Bool(TMpQueueProxy(O).Empty);
      'full': Result := Bool(TMpQueueProxy(O).Full);
      'task_done': TMpQueueProxy(O).TaskDone;
      'join': TMpQueueProxy(O).Join;
    end
  else if (O is TMpAcquirerProxy) and (Name = 'acquire') then
    Result := Bool(TMpAcquirerProxy(O).Acquire(BoolArg(Args, 0),
      FloatArg(Args, 1)))
  else if (O is TMpAcquirerProxy) and (Name = 'release') then
    TMpAcquirerProxy(O).Release
  else if O is TMpConditionProxy then
    case Name of
      'wait': Result := Bool(TMpConditionProxy(O).Wait(
          FloatArg(Args, 0)));
      'notify': TMpConditionProxy(O).Notify(IntArg(Args, 0, 1));
      'notify_all': TMpConditionProxy(O).NotifyAll;
    end
  else if O is TMpEventProxy then
    case Name of
      'is_set': Result := Bool(TMpEventProxy(O).IsSet);
      'set': TMpEventProxy(O).SetEvent;
      'clear': TMpEventProxy(O).Clear;
      'wait': Result := Bool(TMpEventProxy(O).Wait(FloatArg(Args, 0)));
    end
  else if O is TMpBarrierProxy then
    case Name of
      'wait': Result := Int(TMpBarrierProxy(O).Wait(FloatArg(Args, 0)));
      'reset': TMpBarrierProxy(O).Reset;
      'abort': TMpBarrierProxy(O).Abort;
      'parties': Result := Int(TMpBarrierProxy(O).Parties);
      'n_waiting': Result := Int(TMpBarrierProxy(O).Waiting);
      'broken': Result := Bool(TMpBarrierProxy(O).Broken);
    end
  else
    Result := Val(TMpProxy(O).CallMethod(Name, Args, PickleDict));
end;

function ResultProxyMethod(R: TMpAsyncResultProxy; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  case Name of
    'get': Result := Val(R.Get(FloatArg(Args, 0)));
    'wait': R.Wait(FloatArg(Args, 0));
    'ready': Result := Bool(R.Ready);
    'successful': Result := Bool(R.Successful);
  end;
end;

function SocketMethod(S: TPySocket; const Name: string;
  const Args: TPickleValue): TRes;
begin
  Result := None;
  case Name of
    'send': Result := Int(S.Send(Args.Items[0].DataValue));
    'recv': Result := Val(PickleBytes(S.Recv(MpInt(Args.Items[0]))));
    'proto': Result := Int(S.Proto);
    'close': S.Close;
  end;
end;

function TProgram.Method(Obj: TObject; const Name: string;
  const Args: TPickleValue): TRes;
var
  L: TMpListener;
  S: TMpSimpleQueue;
begin
  Result := None;
  if Obj is TMpConnection then
    Result := ConnectionMethod(TMpConnection(Obj), Name, Args)
  else if Obj is TMpProcess then
    Result := ProcessMethod(TMpProcess(Obj), Name, Args)
  else if Obj is TMpQueue then
    Result := QueueMethod(TMpQueue(Obj), Name, Args)
  else if Obj is TMpSocket then
    Result := SocketMethod(TMpSocket(Obj).Socket, Name, Args)
  else if Obj is TMpAsyncResultProxy then
    Result := ResultProxyMethod(TMpAsyncResultProxy(Obj), Name, Args)
  else if Obj is TMpPoolProxy then
    case Name of
      'close': TMpPoolProxy(Obj).Close;
      'terminate': TMpPoolProxy(Obj).Terminate;
      'join': TMpPoolProxy(Obj).Join;
    end
  else if Obj is TMpProxy then
    Result := ProxyMethod(Obj, Name, Args)
  else if Obj is TMpManager then
    Result := ManagerMethod(TMpManager(Obj), Name, Args)
  else if Obj is TMpPoolJob then
    Result := ResultMethod(Obj, Name, Args)
  else if (Obj is TMpSynchronized) or (Obj is TMpRaw) or
    (Obj is TMpSharedMemory) or (Obj is TMpShareableList) then
    Result := SharedMethod(Obj, Name, Args)
  else if (Obj is TMpSemLock) or (Obj is TMpCondition) or
    (Obj is TMpEvent) or (Obj is TMpBarrier) then
    Result := SyncMethod(Obj, Name, Args)
  else if Obj is TMpSimpleQueue then
  begin
    S := TMpSimpleQueue(Obj);
    case Name of
      'put': S.Put(Args.Items[0]);
      'get': Result := Val(S.Get);
      'empty': Result := Bool(S.Empty);
      'close': S.Close;
    end;
  end
  else if Obj is TMpPool then
    case Name of
      'close': TMpPool(Obj).Close;
      'terminate': TMpPool(Obj).Terminate;
      'join': TMpPool(Obj).Join;
    end
  else if Obj is TMpListener then
  begin
    L := TMpListener(Obj);
    case Name of
      'accept': Result := Obj_(L.Accept);
      'close': L.Close;
      'address': Result := Val(L.Address);
      'last_accepted': Result := Val(L.LastAccepted);
    end;
  end
  else
    raise EProgram.Create('method ' + Name);
end;

{ ---- running them ---- }

type
  TJob = record
    P: TProcess;
    Number: Integer;
    Method: TStartMethod;
    Dir: string;
    Errors: string;
    Deadline: QWord;
  end;

var
  Jobs: array[0..SLOTS - 1] of TJob;
  JobCount: Integer = 0;

{ ids and addresses as N }
function Neutral(const S: string): string;
var
  I: Integer;

  function At(const Word: string): Boolean;
  begin
    Result := (Copy(S, I, Length(Word)) = Word) and
      (I + Length(Word) <= Length(S)) and
      (S[I + Length(Word)] in ['0'..'9', 'a'..'f']);
    if not Result then
      Exit;
    Neutral := Neutral + Word + 'N';
    I := I + Length(Word);
    while (I <= Length(S)) and (S[I] in ['0'..'9', 'a'..'f']) do
      Inc(I);
  end;

begin
  Neutral := '';
  I := 1;
  while I <= Length(S) do
    if not (At('pid=') or At('parent=') or At('0x')) then
    begin
      Neutral := Neutral + S[I];
      Inc(I);
    end;
end;

function ReadAll(const Name: string): string;
var
  F: TFileStream;
begin
  F := TFileStream.Create(Name, fmOpenRead or fmShareDenyNone);
  try
    Result := '';
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

procedure ReadErrors(var J: TJob);
var
  Buf: array[0..4095] of Char;
  N: Integer;
  S: string;
begin
  while J.P.Stderr.NumBytesAvailable > 0 do
  begin
    N := J.P.Stderr.Read(Buf, SizeOf(Buf));
    if N <= 0 then
      Break;
    SetString(S, @Buf[0], N);
    J.Errors := J.Errors + S;
  end;
end;

procedure StartJob(Number: Integer; Method: TStartMethod);
var
  J: TJob;
begin
  J := Default(TJob);
  J.Number := Number;
  J.Method := Method;
  J.Dir := IncludeTrailingPathDelimiter(GetTempDir) + Format(
    'mptest_%d_%d_%d', [GetProcessID, Number, Ord(Method)]);
  { a folder of its own to run in: a program can make a socket there, and
    the same program runs next to it with the other start method }
  ForceDirectories(J.Dir + DirectorySeparator + 'cwd');
  J.P := TProcess.Create(nil);
  J.P.Executable := ExpandFileName(ParamStr(0));
  J.P.CurrentDirectory := J.Dir + DirectorySeparator + 'cwd';
  J.P.Parameters.Add('program');
  J.P.Parameters.Add(IntToStr(Number));
  J.P.Parameters.Add(METHODS[Method]);
  J.P.Parameters.Add(J.Dir);
  J.P.Options := [poUsePipes];
  J.P.Execute;
  J.Deadline := GetTickCount64 + TIME_LIMIT;
  Jobs[JobCount] := J;
  Inc(JobCount);
end;

{ what others of its processes still write; a program is over when they all
  are }
procedure ReadRest(var J: TJob);
{$IFDEF UNIX}
var
  P: TPollFd;
  Limit: QWord;
begin
  Limit := GetTickCount64 + 10000;
  P.fd := J.P.Stderr.Handle;
  P.events := POLLIN;
  while GetTickCount64 < Limit do
  begin
    P.revents := 0;
    fpPoll(@P, 1, 100);
    ReadErrors(J);
    if P.revents = POLLHUP then
      Exit;
  end;
end;
{$ELSE}
begin
  ReadErrors(J);
end;
{$ENDIF}

{ the exit code, or a signal with a minus }
function CodeOf(P: TProcess): Integer;
begin
  Result := P.ExitCode;
  {$IFDEF UNIX}
  if P.ExitStatus and $7F <> 0 then
    Result := -(P.ExitStatus and $7F);
  {$ENDIF}
end;

{ the answer of the program that has ended }
function Collect(var J: TJob): string;
var
  Names, L: TStringList;
  R: TSearchRec;
  I: Integer;
begin
  ReadRest(J);
  Names := TStringList.Create;
  L := TStringList.Create;
  Names.CaseSensitive := True;
  Names.UseLocale := False;
  Result := '';
  if FindFirst(J.Dir + DirectorySeparator + '*', faAnyFile, R) = 0 then
  begin
    repeat
      if R.Attr and faDirectory = 0 then
        Names.Add(StringReplace(R.Name, '+', ':', [rfReplaceAll]));
    until FindNext(R) <> 0;
    FindClose(R);
  end;
  Names.Sort;
  for I := 0 to Names.Count - 1 do
  begin
    R.Name := J.Dir + DirectorySeparator +
      StringReplace(Names[I], ':', '+', [rfReplaceAll]);
    Result := Result + '== ' + Names[I] + #10 + ReadAll(R.Name);
    DeleteFile(R.Name);
  end;
  RemoveDir(J.Dir + DirectorySeparator + 'cwd');
  RemoveDir(J.Dir);
  L.Text := J.Errors;
  J.Errors := '';
  for I := 0 to L.Count - 1 do
    if (L[I] <> '') and (Copy(L[I], 1, 2) <> '  ') then
      J.Errors := J.Errors + L[I] + #10;
  if J.Errors <> '' then
    Result := Result + '== stderr'#10 + J.Errors;
  Result := Neutral(Result) + 'exit ' + IntToStr(CodeOf(J.P));
  L.Free;
  Names.Free;
end;

{ waits until less than Limit programs run }
procedure WaitJobs(Limit: Integer);
var
  I: Integer;
  {$IFNDEF UNIX}
  J: Integer;
  {$ENDIF}
  Got, Want, Title: string;
begin
  while JobCount >= Limit do
  begin
    Sleep(5);
    for I := JobCount - 1 downto 0 do
    begin
      ReadErrors(Jobs[I]);
      if Jobs[I].P.Running then
      begin
        if GetTickCount64 < Jobs[I].Deadline then
          Continue;
        Jobs[I].P.Terminate(9);
        Jobs[I].Errors := Jobs[I].Errors + 'TIMEOUT'#10;
      end;
      Got := Collect(Jobs[I]);
      Want := STEPS[Jobs[I].Number].F;
      Title := IntToStr(Jobs[I].Number) + ' ' + METHODS[Jobs[I].Method] +
        ' ';
      if (Jobs[I].Method <> smFork) and (STEPS[Jobs[I].Number].S <> '') then
        Want := STEPS[Jobs[I].Number].S;
      if (Jobs[I].Method = smForkserver) and
        (STEPS[Jobs[I].Number].K <> '') then
        Want := STEPS[Jobs[I].Number].K;
      if ParamCount > 0 then
        WriteLn(STEPS[Jobs[I].Number].C, #10, Got);
      {$IFNDEF UNIX}
      { only Unix has the resource tracker }
      J := Pos(#10'== stderr'#10'resource_tracker.py:', Want);
      if J > 0 then
        Delete(Want, J, Pos(#10'exit ', Want) - J);
      {$ENDIF}
      CheckStr(Want, Got, Title + Copy(STEPS[Jobs[I].Number].C, 1, 60));
      Jobs[I].P.Free;
      Dec(JobCount);
      Jobs[I] := Jobs[JobCount];
    end;
  end;
end;

procedure RunAll;
var
  I: Integer;
  Method: TStartMethod;
begin
  for I := 0 to High(STEPS) do
    for Method := Low(Method) to High(Method) do
    begin
      if (ParamCount > 0) and (IntToStr(I) <> ParamStr(1)) then
        Continue;
      if (ParamCount > 1) and (ParamStr(2) <> METHODS[Method]) then
        Continue;
      {$IFNDEF UNIX}
      if (Method <> smSpawn) or (Pos('"posix":1', STEPS[I].C) > 0) then
        Continue;
      {$ENDIF}
      {$IFNDEF LINUX}
      if Method = smForkserver then
        Continue;
      {$ENDIF}
      WaitJobs(SLOTS);
      StartJob(I, Method);
    end;
  WaitJobs(1);
end;

procedure RegisterAll;
begin
  MpRegister('section', @Section);
  MpRegister('sq', @Sq);
  MpRegister('div', @DivOf);
  MpRegister('fail', @Fail);
  MpRegister('slow', @Slow);
  MpRegister('pid', @PidOf);
  MpRegister('daemon', @Daemon);
  MpRegister('add', @Add);
  MpRegister('getinit', @GetInit);
  MpRegister('quit', @Quit);
  MpRegister('nested', @Nested);
  MpRegister('sendto', @SendTo);
  MpRegister('kw', @KwOf);
  MpRegister('kwsection', @KwSection);
  MpRegister('init', @Init);
  MpRegister('badinit', @BadInit);
  MpRegister('action', @Action);
  MpRegister('slowproc', @SlowProc);
  MpRegisterManaged('Counter', TCounter);
  MpRegisterManaged('TheCounter', @TheCounter);
end;

begin
  MakeTypes;
  Started := PickleInt(0);
  RegisterAll;
  MpFreezeSupport;
  if ParamStr(1) = 'program' then
  begin
    LogDir := ParamStr(4);
    MpSetStartMethod(ParamStr(3));
    Current := TProgram.Create(STEPS[StrToInt(ParamStr(2))].C);
    Current.Run('main');
    if Pos('"keep":1', Current.FSource) = 0 then
      Current.FreeVars;
    Current.FSteps := Default(TJsonValue);
    FreeAndNil(Current);
    FreeTypes;
    Halt(0);
  end;
  RunAll;
  FreeTypes;
  Halt(TestFinish);
end.
