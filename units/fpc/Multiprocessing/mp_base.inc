{ values, functions, objects in values, and util.py }

const
  { the module in a pkGlobal that stands for an object of this unit in
    memory; the name is its address }
  OBJECT_MODULE = '__mp_object__';
  { the same in a pickle; the name is the class }
  CLASS_MODULE = '__mp_class__';

{ ---- exceptions ---- }

function EMpProcessError.PyName: string;
begin
  Result := 'ProcessError';
end;

function EMpBufferTooShort.PyName: string;
begin
  Result := 'BufferTooShort';
end;

function EMpTimeoutError.PyName: string;
begin
  Result := 'TimeoutError';
end;

function EMpAuthenticationError.PyName: string;
begin
  Result := 'AuthenticationError';
end;

function EMpEmpty.PyName: string;
begin
  Result := 'Empty';
end;

function EMpFull.PyName: string;
begin
  Result := 'Full';
end;

function EMpPicklingError.PyName: string;
begin
  Result := 'PicklingError';
end;

function EMpMaybeEncodingError.PyName: string;
begin
  Result := 'MaybeEncodingError';
end;

function EMpRemoteError.PyName: string;
begin
  Result := 'RemoteError';
end;

function EMpBrokenBarrierError.PyName: string;
begin
  Result := 'BrokenBarrierError';
end;

constructor EMpOtherError.CreateNamed(const AName, Msg: string);
begin
  inherited Create(Msg);
  FName := AName;
end;

function EMpOtherError.PyName: string;
begin
  Result := FName;
end;

function EMpSystemExit.PyName: string;
begin
  Result := 'SystemExit';
end;

function MpExcName(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else if E is EThreadingError then
    { without the name of the module in front }
    Result := Copy(EThreadingError(E).PyType,
      LastDelimiter('.', EThreadingError(E).PyType) + 1, MaxInt)
  else if E is EPickleError then
    Result := PickleErrorName(E)
  else
    Result := LogPyTypeOf(E);
end;

function MpExcRepr(E: Exception): string;
begin
  if E is EMpMaybeEncodingError then
    Exit('<MaybeEncodingError: ' + E.Message + '>');
  Result := MpExcName(E) + '(';
  if (E is EPyOSError) and EPyOSError(E).HasErrno then
    Result := Result + IntToStr(EPyOSError(E).Errno) + ', ' +
      PythonReprStr(EPyOSError(E).StrError)
  { the message of these is already a repr }
  else if (E is EPyKeyError) or (E is EMpBufferTooShort) then
    Result := Result + E.Message
  else if E is EMpSystemExit then
  begin
    { a code of None is not shown }
    if EMpSystemExit(E).Code.Kind <> pkNone then
      Result := Result + MpRepr(EMpSystemExit(E).Code);
  end
  else if E.Message <> '' then
    Result := Result + PythonReprStr(E.Message);
  Result := Result + ')';
end;

{ an exception as a value: name, message, errno and strerror }
function ExcToValue(E: Exception): TPickleValue;
begin
  Result := PickleTuple;
  PickleListAppend(Result, PickleStr(MpExcName(E)));
  PickleListAppend(Result, PickleStr(E.Message));
  if (E is EPyOSError) and EPyOSError(E).HasErrno then
  begin
    PickleListAppend(Result, PickleInt(EPyOSError(E).Errno));
    PickleListAppend(Result, PickleStr(EPyOSError(E).StrError));
    PickleListAppend(Result, PickleStr(EPyOSError(E).Filename));
  end;
end;

function ExcFromValue(const V: TPickleValue): Exception;
var
  Name, Msg: string;
begin
  Name := V.Items[0].StringValue;
  Msg := V.Items[1].StringValue;
  { this one came with an errno, so the class follows from it }
  if Length(V.Items) > 2 then
    Exit(PyOSErrorClass(MpInt(V.Items[2])).CreateFile(MpInt(V.Items[2]),
      V.Items[3].StringValue, V.Items[4].StringValue));
  case Name of
    'TypeError': Result := EPyTypeError.Create(Msg);
    'ValueError': Result := EPyValueError.Create(Msg);
    'RuntimeError': Result := EPyRuntimeError.Create(Msg);
    'NotImplementedError': Result := EPyNotImplementedError.Create(Msg);
    'LookupError': Result := EPyLookupError.Create(Msg);
    'KeyError': Result := EPyKeyError.Create(Msg);
    'IndexError': Result := EPyIndexError.Create(Msg);
    'ArithmeticError': Result := EPyArithmeticError.Create(Msg);
    'OverflowError': Result := EPyOverflowError.Create(Msg);
    'AttributeError': Result := EPyAttributeError.Create(Msg);
    'AssertionError': Result := EPyAssertionError.Create(Msg);
    'BufferError': Result := EPyBufferError.Create(Msg);
    'EOFError': Result := EPyEOFError.Create(Msg);
    'ImportError': Result := EPyImportError.Create(Msg);
    'ModuleNotFoundError': Result := EPyModuleNotFoundError.Create(Msg);
    'UnicodeError': Result := EPyUnicodeError.Create(Msg);
    'MemoryError': Result := EPyMemoryError.Create(Msg);
    'OSError': Result := EPyOSError.Create(Msg);
    'BlockingIOError': Result := EPyBlockingIOError.Create(Msg);
    'ChildProcessError': Result := EPyChildProcessError.Create(Msg);
    'ConnectionError': Result := EPyConnectionError.Create(Msg);
    'BrokenPipeError': Result := EPyBrokenPipeError.Create(Msg);
    'ConnectionAbortedError':
      Result := EPyConnectionAbortedError.Create(Msg);
    'ConnectionRefusedError':
      Result := EPyConnectionRefusedError.Create(Msg);
    'ConnectionResetError': Result := EPyConnectionResetError.Create(Msg);
    'FileExistsError': Result := EPyFileExistsError.Create(Msg);
    'FileNotFoundError': Result := EPyFileNotFoundError.Create(Msg);
    'InterruptedError': Result := EPyInterruptedError.Create(Msg);
    'IsADirectoryError': Result := EPyIsADirectoryError.Create(Msg);
    'NotADirectoryError': Result := EPyNotADirectoryError.Create(Msg);
    'PermissionError': Result := EPyPermissionError.Create(Msg);
    'ProcessLookupError': Result := EPyProcessLookupError.Create(Msg);
    'ProcessError': Result := EMpProcessError.Create(Msg);
    'BufferTooShort': Result := EMpBufferTooShort.Create(Msg);
    'TimeoutError': Result := EMpTimeoutError.Create(Msg);
    'AuthenticationError': Result := EMpAuthenticationError.Create(Msg);
    'Empty': Result := EMpEmpty.Create(Msg);
    'Full': Result := EMpFull.Create(Msg);
    'PicklingError': Result := EMpPicklingError.Create(Msg);
    'MaybeEncodingError': Result := EMpMaybeEncodingError.Create(Msg);
    'RemoteError': Result := EMpRemoteError.Create(Msg);
    'BrokenBarrierError': Result := EMpBrokenBarrierError.Create(Msg);
  else
    { unknown here, but the name is kept }
    Result := EMpOtherError.CreateNamed(Name, Msg);
  end;
end;

{ ---- values ---- }

function MpRef(Obj: TMpObject): TPickleValue;
begin
  if Obj = nil then
    Result := PickleNone
  else
    { only good in this process, so it is replaced before it is sent }
    Result := PickleGlobal(OBJECT_MODULE, IntToStr(PtrInt(Pointer(Obj))));
end;

function MpIsObj(const V: TPickleValue): Boolean;
begin
  Result := (V.Kind = pkGlobal) and (V.GlobalModule = OBJECT_MODULE);
end;

function MpObj(const V: TPickleValue): TMpObject;
begin
  { None stands for nil }
  if V.Kind = pkNone then
    Exit(nil);
  if not MpIsObj(V) then
    raise EPyTypeError.Create('''' + MpTypeName(V) +
      ''' is not an object of multiprocessing');
  Result := TMpObject(Pointer(PtrInt(StrToInt64(V.GlobalName))));
end;

procedure AddArgs(var V: TPickleValue; const A: array of const);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    case A[I].VType of
      vtInteger: PickleListAppend(V, PickleInt(A[I].VInteger));
      { a constant in the list comes as a pointer to it }
      vtInt64: PickleListAppend(V, PickleInt(A[I].VInt64^));
      vtQWord: PickleListAppend(V, PickleBigInt(BigFromUInt64(
        A[I].VQWord^)));
      vtBoolean: PickleListAppend(V, PickleBool(A[I].VBoolean));
      vtExtended: PickleListAppend(V, PickleFloat(A[I].VExtended^));
      vtChar: PickleListAppend(V, PickleStr(A[I].VChar));
      vtString: PickleListAppend(V, PickleStr(A[I].VString^));
      vtPChar: PickleListAppend(V, PickleStr(A[I].VPChar));
      { the pointer is the text itself }
      vtAnsiString: PickleListAppend(V, PickleStr(AnsiString(
        A[I].VAnsiString)));
      vtObject:
        { only objects of this unit can travel }
        if (A[I].VObject = nil) or (A[I].VObject is TMpObject) then
          PickleListAppend(V, MpRef(TMpObject(A[I].VObject)))
        else
          raise EPyTypeError.Create('cannot pickle ''' +
            A[I].VObject.ClassName + ''' object');
      vtPointer:
        if A[I].VPointer = nil then
          PickleListAppend(V, PickleNone)
        { a value given with @ }
        else
          PickleListAppend(V, TPickleValue(A[I].VPointer^));
    else
      raise EPyTypeError.Create('cannot pickle this type');
    end;
end;

function MpArgs(const A: array of const): TPickleValue;
begin
  Result := PickleTuple;
  AddArgs(Result, A);
end;

function MpList(const A: array of const): TPickleValue;
begin
  Result := PickleList;
  AddArgs(Result, A);
end;

function MpInt(const V: TPickleValue): Int64;
begin
  case V.Kind of
    pkInt:
      { Python has no limit here, Int64 has }
      if not BigTryToInt64(V.IntValue, Result) then
        raise EPyOverflowError.Create('int too big to convert');
    { bool is a kind of int in Python }
    pkBool: Result := Ord(V.BoolValue);
  else
    raise EPyTypeError.Create('''' + MpTypeName(V) +
      ''' object cannot be interpreted as an integer');
  end;
end;

function MpFloat(const V: TPickleValue): Double;
begin
  case V.Kind of
    pkFloat: Result := V.FloatValue;
    pkInt: Result := BigToDouble(V.IntValue);
    pkBool: Result := Ord(V.BoolValue);
  else
    raise EPyTypeError.Create('must be real number, not ' + MpTypeName(V));
  end;
end;

function ToBytes(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function ToText(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function MpBytes(const S: RawByteString): TPickleValue;
begin
  Result := PickleBytes(ToBytes(S));
end;

function MpText(const V: TPickleValue): RawByteString;
begin
  case V.Kind of
    pkStr: Result := V.StringValue;
    pkBytes, pkByteArray: Result := ToText(V.DataValue);
  else
    raise EPyTypeError.Create('expected str or bytes, got ' +
      MpTypeName(V));
  end;
end;

function MpTypeName(const V: TPickleValue): string;
begin
  if MpIsObj(V) then
    Result := MpObj(V).PyType
  else
    Result := PickleTypeName(V);
end;

function JoinReprs(const A: array of TPickleValue): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + MpRepr(A[I]);
  end;
end;

function MpRepr(const V: TPickleValue): string;
var
  I: Integer;
begin
  case V.Kind of
    pkNone: Result := 'None';
    pkBool:
      if V.BoolValue then
        Result := 'True'
      else
        Result := 'False';
    pkInt: Result := BigToString(V.IntValue);
    pkFloat: Result := PythonFloatRepr(V.FloatValue);
    pkStr: Result := PythonReprStr(V.StringValue);
    pkBytes: Result := PythonReprBytes(ToText(V.DataValue));
    pkByteArray:
      Result := 'bytearray(' + PythonReprBytes(ToText(V.DataValue)) + ')';
    pkList: Result := '[' + JoinReprs(V.Items) + ']';
    pkTuple:
      { a tuple with one element needs the comma }
      if Length(V.Items) = 1 then
        Result := '(' + MpRepr(V.Items[0]) + ',)'
      else
        Result := '(' + JoinReprs(V.Items) + ')';
    pkSet:
      { an empty pair of braces would be a dict }
      if V.Items = nil then
        Result := 'set()'
      else
        Result := '{' + JoinReprs(V.Items) + '}';
    pkFrozenSet:
      if V.Items = nil then
        Result := 'frozenset()'
      else
        Result := 'frozenset({' + JoinReprs(V.Items) + '})';
    pkDict:
      begin
        Result := '{';
        for I := 0 to High(V.Keys) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + MpRepr(V.Keys[I]) + ': ' +
            MpRepr(V.DictValues[I]);
        end;
        Result := Result + '}';
      end;
    pkDate, pkTime, pkDateTime: Result := PickleDateTimeText(V);
  else
    if MpIsObj(V) then
      Result := MpObj(V).Repr
    else if V.Kind = pkGlobal then
      Result := '<' + V.GlobalModule + '.' + V.GlobalName + '>'
    else
      Result := '<' + MpTypeName(V) + '>';
  end;
end;

function IsNumber(const V: TPickleValue): Boolean;
begin
  Result := V.Kind in [pkBool, pkInt, pkFloat];
end;

{ a number with a fraction, inf or nan compares as a float }
function CompareNumbers(const A, B: TPickleValue; out Order: Integer):
  Boolean;
var
  X, Y: Double;

  { the exact integer, for a float without a fraction }
  function Whole(const V: TPickleValue): TBigNum;
  begin
    if V.Kind = pkInt then
      Result := V.IntValue
    else if V.Kind = pkBool then
      Result := BigFromInt64(Ord(V.BoolValue))
    else
      Result := BigFromDoubleExact(V.FloatValue);
  end;

  function Fits(const V: TPickleValue): Boolean;
  begin
    Result := (V.Kind <> pkFloat) or (not IsNan(V.FloatValue) and
      not IsInfinite(V.FloatValue) and (Frac(V.FloatValue) = 0));
  end;

begin
  Result := True;
  { exact, so large integers are not rounded }
  if Fits(A) and Fits(B) then
  begin
    Order := BigCompare(Whole(A), Whole(B));
    Exit;
  end;
  X := MpFloat(A);
  { else at least one has a fraction, or is inf or nan }
  Y := MpFloat(B);
  Order := 0;
  if IsNan(X) or IsNan(Y) then
    { nan has no order }
    Exit(False);
  if X < Y then
    Order := -1
  else if X > Y then
    Order := 1;
end;

function FindKey(const V, Key: TPickleValue): Integer;
begin
  { a simple search, as the dicts here are small }
  for Result := 0 to High(V.Keys) do
    if MpEqual(V.Keys[Result], Key) then
      Exit;
  Result := -1;
end;

function MpEqual(const A, B: TPickleValue): Boolean;
var
  I, J: Integer;
begin
  if IsNumber(A) and IsNumber(B) then
  begin
    Result := CompareNumbers(A, B, I) and (I = 0);
    Exit;
  end;
  { bytes and bytearray can be equal }
  if (A.Kind in [pkBytes, pkByteArray]) and
    (B.Kind in [pkBytes, pkByteArray]) then
    Exit(ToText(A.DataValue) = ToText(B.DataValue));
  if (A.Kind in [pkSet, pkFrozenSet]) and
    { every element must be in the other one; there are no doubles }
    (B.Kind in [pkSet, pkFrozenSet]) then
  begin
    if Length(A.Items) <> Length(B.Items) then
      Exit(False);
    for I := 0 to High(A.Items) do
    begin
      J := 0;
      while (J < Length(B.Items)) and not MpEqual(A.Items[I], B.Items[J]) do
        Inc(J);
      if J = Length(B.Items) then
        Exit(False);
    end;
    Exit(True);
  end;
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    pkList, pkTuple:
      begin
        Result := Length(A.Items) = Length(B.Items);
        I := 0;
        while Result and (I < Length(A.Items)) do
        begin
          Result := MpEqual(A.Items[I], B.Items[I]);
          Inc(I);
        end;
      end;
    pkDict:
      begin
        Result := Length(A.Keys) = Length(B.Keys);
        I := 0;
        while Result and (I < Length(A.Keys)) do
        begin
          { the order of the keys does not count }
          J := FindKey(B, A.Keys[I]);
          Result := (J >= 0) and MpEqual(A.DictValues[I], B.DictValues[J]);
          Inc(I);
        end;
      end;
  else
    Result := PickleEqual(A, B);
  end;
end;

function MpLess(const A, B: TPickleValue): Boolean;
var
  I: Integer;
begin
  if IsNumber(A) and IsNumber(B) then
  begin
    Result := CompareNumbers(A, B, I) and (I < 0);
    Exit;
  end;
  if (A.Kind = pkStr) and (B.Kind = pkStr) then
    Exit(CompareStr(A.StringValue, B.StringValue) < 0);
  if (A.Kind in [pkBytes, pkByteArray]) and
    (B.Kind in [pkBytes, pkByteArray]) then
    Exit(CompareStr(ToText(A.DataValue), ToText(B.DataValue)) < 0);
  if (A.Kind = B.Kind) and (A.Kind in [pkList, pkTuple]) then
  begin
    I := 0;
    while (I < Length(A.Items)) and (I < Length(B.Items)) do
    begin
      { the first difference decides }
      if not MpEqual(A.Items[I], B.Items[I]) then
        Exit(MpLess(A.Items[I], B.Items[I]));
      Inc(I);
    end;
    { all equal so far, so the shorter one is less }
    Exit(Length(A.Items) < Length(B.Items));
  end;
  raise EPyTypeError.Create('''<'' not supported between instances of ''' +
    MpTypeName(A) + ''' and ''' + MpTypeName(B) + '''');
end;

{ ---- the registry of functions and classes ---- }

type
  TRegisteredFn = record
    Name: string;
    Fn: TMpCallable;
  end;

var
  Functions: array of TRegisteredFn;
  Classes_: array of TMpObjectClass;

procedure AddFunction(const Name: string; const Fn: TMpCallable);
var
  I: Integer;
begin
  I := 0;
  { the same name again replaces the function }
  while (I < Length(Functions)) and (Functions[I].Name <> Name) do
    Inc(I);
  if I = Length(Functions) then
    SetLength(Functions, I + 1);
  Functions[I].Name := Name;
  Functions[I].Fn := Fn;
end;

function NoCallable: TMpCallable;
begin
  Result := Default(TMpCallable);
end;

function FuncCallable(Func: TMpFunc): TMpCallable;
begin
  Result := NoCallable;
  Result.Func := Func;
end;

function ProcCallable(Proc: TMpProc): TMpCallable;
begin
  Result := NoCallable;
  Result.Proc := Proc;
end;

function KwCallable(Func: TMpKwFunc): TMpCallable;
begin
  Result := NoCallable;
  Result.KwFunc := Func;
end;

procedure MpRegister(const Name: string; Func: TMpFunc);
begin
  AddFunction(Name, FuncCallable(Func));
end;

procedure MpRegister(const Name: string; Proc: TMpProc);
begin
  AddFunction(Name, ProcCallable(Proc));
end;

procedure MpRegister(const Name: string; Func: TMpKwFunc);
begin
  AddFunction(Name, KwCallable(Func));
end;

procedure MpRegister(const Name: string; Proc: TMpKwProc);
var
  Fn: TMpCallable;
begin
  Fn := NoCallable;
  Fn.KwProc := Proc;
  AddFunction(Name, Fn);
end;

function IsCallable(const Fn: TMpCallable): Boolean;
begin
  Result := Assigned(Fn.Func) or Assigned(Fn.Proc) or
    Assigned(Fn.KwFunc) or Assigned(Fn.KwProc);
end;

function SameCallable(const A, B: TMpCallable): Boolean;
begin
  { only one of the fields is set, the others are nil }
  Result := (A.Func = B.Func) and (A.Proc = B.Proc) and
    (A.KwFunc = B.KwFunc) and (A.KwProc = B.KwProc);
end;

{ the pickle of a function is its name }
function FunctionName(const Fn: TMpCallable): TPickleValue;
var
  I: Integer;
begin
  if not IsCallable(Fn) then
    Exit(PickleNone);
  for I := 0 to High(Functions) do
    if SameCallable(Functions[I].Fn, Fn) then
      Exit(PickleStr(Functions[I].Name));
  raise EMpPicklingError.Create('Can''t pickle a function that was not ' +
    'given to MpRegister');
end;

function FunctionOf(const Name: TPickleValue): TMpCallable;
var
  I: Integer;
begin
  if Name.Kind = pkNone then
    { None stands for no function }
    Exit(NoCallable);
  for I := 0 to High(Functions) do
    if Functions[I].Name = Name.StringValue then
      Exit(Functions[I].Fn);
  raise EPyAttributeError.Create('Can''t get attribute ' +
    PythonReprStr(Name.StringValue) + ' on <module ''__main__''>');
{ the text that Python shows for a missing function }
end;

function CallIt(const Fn: TMpCallable; const Args, Kwds: TPickleValue):
  TPickleValue;
begin
  { a procedure gives None, as in Python }
  Result := PickleNone;
  if Assigned(Fn.KwFunc) then
    Exit(Fn.KwFunc(Args, Kwds));
  if Assigned(Fn.KwProc) then
  begin
    Fn.KwProc(Args, Kwds);
    Exit;
  end;
  if Kwds.Keys <> nil then
    raise EPyTypeError.Create('the function got an unexpected keyword ' +
      'argument ' + MpRepr(Kwds.Keys[0]));
  if Assigned(Fn.Func) then
    Result := Fn.Func(Args)
  else
    Fn.Proc(Args);
end;

procedure MpRegisterClass(AClass: TMpObjectClass);
var
  I: Integer;
begin
  for I := 0 to High(Classes_) do
    if Classes_[I] = AClass then
      Exit;
  SetLength(Classes_, Length(Classes_) + 1);
  Classes_[High(Classes_)] := AClass;
end;

function ClassOfName(const Name: string): TMpObjectClass;
var
  I: Integer;
begin
  for I := 0 to High(Classes_) do
    { class names have no big and small letters in Pascal, but here they do }
    if Classes_[I].ClassName = Name then
      Exit(Classes_[I]);
  raise EPyAttributeError.Create('Can''t get the class ' + Name);
end;

{ ---- pickles with objects in them ---- }

threadvar
  { the process that is being started by "spawn" }
  SpawningPopen: TMpPopen;

var
  { what the process of a fork server got from its parent; an index into
    this stands for a descriptor }
  InheritedFds: array of LongInt;

{ DupFd.detach: the handle for a number that DuplicateForChild gave }
function InheritedHandle(N: TMpHandle): TMpHandle;
begin
  Result := N;
  if InheritedFds <> nil then
    Result := InheritedFds[N];
end;

function HasGlobal(const V: TPickleValue; const Module: string): Boolean;
var
  I: Integer;
begin
  if (V.Kind = pkGlobal) and (V.GlobalModule = Module) then
    Exit(True);
  Result := False;
  { look also into lists, tuples and sets }
  for I := 0 to High(V.Items) do
    if HasGlobal(V.Items[I], Module) then
      Exit(True);
  { and into the keys and values of dicts }
  for I := 0 to High(V.DictValues) do
    if HasGlobal(V.DictValues[I], Module) or
      HasGlobal(V.Keys[I], Module) then
      Exit(True);
end;

function HasObject(const V: TPickleValue): Boolean;
begin
  Result := HasGlobal(V, OBJECT_MODULE);
end;

{ replaces the objects by class, number and state; the second time by the
  number alone }
function Reduced(const V: TPickleValue; Seen: TList): TPickleValue;
var
  I: Integer;
  Obj: TMpObject;
begin
  if MpIsObj(V) then
  begin
    Obj := MpObj(V);
    { seen before in this pickle, so its number is enough }
    I := Seen.IndexOf(Obj);
    Result := PickleTuple;
    if I >= 0 then
    begin
      PickleListAppend(Result, PickleGlobal(CLASS_MODULE, '#'));
      PickleListAppend(Result, PickleInt(I));
      Exit;
    end;
    { before its state, which can lead back to it }
    Seen.Add(Obj);
    PickleListAppend(Result, PickleGlobal(CLASS_MODULE, Obj.ClassName));
    { the state can hold objects too }
    PickleListAppend(Result, Reduced(Obj.GetState, Seen));
    Exit;
  end;
  Result := V;
  { most values have none, so they are not copied }
  if not HasObject(V) then
    Exit;
  Result.Items := Copy(V.Items);
  Result.Keys := Copy(V.Keys);
  Result.DictValues := Copy(V.DictValues);
  for I := 0 to High(Result.Items) do
    Result.Items[I] := Reduced(V.Items[I], Seen);
  for I := 0 to High(Result.DictValues) do
  begin
    Result.Keys[I] := Reduced(V.Keys[I], Seen);
    Result.DictValues[I] := Reduced(V.DictValues[I], Seen);
  end;
end;

function HasReduced(const V: TPickleValue): Boolean;
begin
  Result := HasGlobal(V, CLASS_MODULE);
end;

function Rebuilt(const V: TPickleValue; Seen: TList): TPickleValue;
var
  I: Integer;
  Obj: TMpObject;
begin
  { the pair that Reduced has made }
  if (V.Kind = pkTuple) and (Length(V.Items) = 2) and
    (V.Items[0].Kind = pkGlobal) and
    (V.Items[0].GlobalModule = CLASS_MODULE) then
  begin
    { an object that has been built already }
    if V.Items[0].GlobalName = '#' then
      Exit(MpRef(TMpObject(Seen[MpInt(V.Items[1])])));
    Obj := ClassOfName(V.Items[0].GlobalName).CreateBare;
    { in the same order as in Reduced, so the numbers fit }
    Seen.Add(Obj);
    Obj.SetState(Rebuilt(V.Items[1], Seen));
    Exit(MpRef(Obj));
  end;
  Result := V;
  if not HasReduced(V) then
    Exit;
  { V and Result share their arrays: make them unique first }
  Result.Items := Copy(V.Items);
  Result.Keys := Copy(V.Keys);
  Result.DictValues := Copy(V.DictValues);
  for I := 0 to High(Result.Items) do
    Result.Items[I] := Rebuilt(V.Items[I], Seen);
  for I := 0 to High(Result.DictValues) do
  begin
    Result.Keys[I] := Rebuilt(V.Keys[I], Seen);
    Result.DictValues[I] := Rebuilt(V.DictValues[I], Seen);
  end;
end;

{ V without addresses in it }
function Portable(const V: TPickleValue): TPickleValue;
var
  Seen: TList;
begin
  if not HasObject(V) then
    Exit(V);
  Seen := TList.Create;
  try
    Result := Reduced(V, Seen);
  finally
    Seen.Free;
  end;
end;

function MpDumps(const V: TPickleValue): TByteArray;
begin
  Result := PickleDumps(Portable(V));
{ no address may leave the process }
end;

function MpLoads(const Data: TByteArray): TPickleValue;
var
  Seen: TList;
begin
  Result := PickleLoads(Data);
  { an address can only come from this process }
  if HasObject(Result) then
    raise EMpPicklingError.Create('invalid object in a pickle');
  if not HasReduced(Result) then
    Exit;
  Seen := TList.Create;
  try
    Result := Rebuilt(Result, Seen);
  finally
    Seen.Free;
  end;
end;

{ ---- other ways to send values ---- }

var
  Serializers: array of TMpSerializer;

procedure MpRegisterSerializer(const Name: string; Dumps: TMpDumps;
  Loads: TMpLoads);
var
  S: TMpSerializer;
begin
  S.Name := Name;
  S.Dumps := Dumps;
  S.Loads := Loads;
  Insert(S, Serializers, 0);
end;

function SerializerOf(const Name: string): TMpSerializer;
var
  I: Integer;
begin
  for I := 0 to High(Serializers) do
    if Serializers[I].Name = Name then
      Exit(Serializers[I]);
  raise EPyKeyError.Create(PythonReprStr(Name));
end;

{ ---- the list of objects that notice a fork ---- }

var
  BaseLock: TRTLCriticalSection;
  FirstWatched, LastWatched: TMpObject;

procedure TMpObject.AfterFork;
begin
end;

procedure TMpObject.WatchForks;
begin
  EnterCriticalSection(BaseLock);
  { put it at the end of the list, so older ones come first }
  FPrev := LastWatched;
  if LastWatched = nil then
    FirstWatched := Self
  else
    LastWatched.FNext := Self;
  LastWatched := Self;
  FListed := True;
  LeaveCriticalSection(BaseLock);
end;

constructor TMpObject.Create;
begin
  inherited Create;
end;

constructor TMpObject.CreateBare;
begin
  inherited Create;
end;

destructor TMpObject.Destroy;
begin
  if FListed then
  begin
    { take it out of the list }
    EnterCriticalSection(BaseLock);
    if FPrev = nil then
      FirstWatched := FNext
    else
      FPrev.FNext := FNext;
    if FNext = nil then
      LastWatched := FPrev
    else
      FNext.FPrev := FPrev;
    LeaveCriticalSection(BaseLock);
  end;
  inherited Destroy;
end;

function TMpObject.GetState: TPickleValue;
begin
  raise EPyTypeError.Create('cannot pickle ''' + PyType + ''' object');
  { never reached, but the compiler wants a result }
  Result := PickleNone;
end;

procedure TMpObject.SetState(const State: TPickleValue);
begin
  raise EPyTypeError.Create('cannot unpickle ''' + PyType + ''' object');
end;

function TMpObject.PyType: string;
begin
  Result := ClassName;
end;

function TMpObject.Repr: string;
begin
  Result := PyType;
  if PyModule <> '' then
    Result := PyModule + '.' + Result;
  { twelve digits, as Python shows an address }
  Result := Format('<%s object at 0x%s>', [Result,
    LowerCase(HexStr(PtrUInt(Self), 12))]);
end;

function TMpObject.PyModule: string;
begin
  Result := '';
end;

procedure TMpObject.AssertSpawning;
begin
  { only set while a process is started }
  if SpawningPopen = nil then
    raise EPyRuntimeError.Create(PyType + ' objects should only be shared ' +
      'between processes through inheritance');
end;

{ ---- the logger ---- }

var
  Logger: TLogLogger = nil;
  LoggingToStderr: Boolean = False;
  StderrHandler: TLogStderrHandler = nil;
  StderrFormat: TLogFormatter = nil;

procedure MpGetLogger;
begin
  { the logger is made only once }
  if Logger <> nil then
    Exit;
  Logger := LogGetLogger('multiprocessing');
  { its messages do not go to the handlers of the program }
  Logger.Propagate := False;
end;

procedure MpLogToStderr(Level: Integer);
begin
  MpGetLogger;
  { only one handler, also when called twice }
  if StderrHandler = nil then
  begin
    StderrFormat := TLogFormatter.Create(
      '[%(levelname)s/%(processName)s] %(message)s');
    StderrHandler := TLogStderrHandler.Create;
    StderrHandler.SetFormatter(StderrFormat);
    Logger.AddHandler(StderrHandler);
  end;
  if Level <> 0 then
    Logger.SetLevel(Level);
  LoggingToStderr := True;
end;

procedure LogIt(Level: Integer; const Msg: string);
begin
  { without MpGetLogger nothing is logged }
  if Logger <> nil then
    Logger.Log(Level, Msg);
end;

procedure SubDebug(const Msg: string);
begin
  LogIt(MP_SUBDEBUG, Msg);
end;

procedure Debug(const Msg: string);
begin
  LogIt(LOG_DEBUG, Msg);
end;

procedure Info(const Msg: string);
begin
  LogIt(LOG_INFO, Msg);
end;

{ ---- finalizers ---- }

type
  TFinalProc = procedure of object;

  { util.Finalize: runs its method once, by a call or at the end of the
    process that made it. With a priority of None only by a call. }
  TFinalizer = class
  private
    FProc: TFinalProc;
    FPriority, FOrder, FPid: Integer;
  public
    constructor Create(AProc: TFinalProc; APriority: Integer);
    { runs it, and frees it }
    procedure Call;
    procedure Cancel;
  end;

var
  Finalizers: array of TFinalizer;
  FinalizerCount: Integer = 0;
  Exiting: Boolean = False;

function CurrentPid: Integer;
begin
  Result := GetProcessID;
end;

constructor TFinalizer.Create(AProc: TFinalProc; APriority: Integer);
begin
  inherited Create;
  FProc := AProc;
  FPriority := APriority;
  { a forked child must not run it }
  FPid := CurrentPid;
  EnterCriticalSection(BaseLock);
  FOrder := FinalizerCount;
  Inc(FinalizerCount);
  SetLength(Finalizers, Length(Finalizers) + 1);
  Finalizers[High(Finalizers)] := Self;
  LeaveCriticalSection(BaseLock);
end;

{ takes F out of the registry; False if it was not there }
function RemoveFinalizer(F: TFinalizer): Boolean;
var
  I: Integer;
begin
  Result := False;
  EnterCriticalSection(BaseLock);
  for I := 0 to High(Finalizers) do
    if Finalizers[I] = F then
    begin
      Delete(Finalizers, I, 1);
      Result := True;
      Break;
    end;
  LeaveCriticalSection(BaseLock);
end;

procedure TFinalizer.Call;
begin
  { not if it ran already, or belongs to the parent }
  if RemoveFinalizer(Self) and (FPid = CurrentPid) then
    FProc();
  Free;
end;

procedure TFinalizer.Cancel;
begin
  RemoveFinalizer(Self);
  Free;
end;

{ bool(V) }
function Truth(const V: TPickleValue): Boolean;
begin
  case V.Kind of
    pkNone: Result := False;
    pkBool: Result := V.BoolValue;
    pkInt: Result := not BigIsZero(V.IntValue);
    pkFloat: Result := V.FloatValue <> 0;
    pkStr: Result := V.StringValue <> '';
    pkBytes, pkByteArray: Result := V.DataValue <> nil;
    pkDict: Result := V.Keys <> nil;
    pkList, pkTuple, pkSet, pkFrozenSet: Result := V.Items <> nil;
  else
    Result := True;
  end;
end;

{ traceback.format_exception, with the names of Python }
function ExcLines(E: Exception): TStringArray;
var
  X: TExcValue;
begin
  X := ExcValueOf(E);
  try
    if E is EThreadingError then
      X.TypeName := EThreadingError(E).PyType
    { the name in Python, not the class in Pascal }
    else if not (E is EPyError) then
      X.TypeName := MpExcName(E);
    Result := FormatException(X);
  finally
    X.Free;
  end;
end;

procedure PrintExc(E: Exception);
var
  I: Integer;
  Lines: TStringArray;
begin
  Lines := ExcLines(E);
  for I := 0 to High(Lines) do
    Write(StdErr, Lines[I]);
  Flush(StdErr);
end;

{ the highest priority first, and of the same the last one made }
procedure RunFinalizers(MinPriority: Integer);
var
  I, Best: Integer;
  Todo: array of TFinalizer;
  F: TFinalizer;
begin
  { first a copy, as the calls change the list }
  Todo := nil;
  EnterCriticalSection(BaseLock);
  for I := 0 to High(Finalizers) do
    if Finalizers[I].FPriority >= MinPriority then
    begin
      SetLength(Todo, Length(Todo) + 1);
      Todo[High(Todo)] := Finalizers[I];
    end;
  LeaveCriticalSection(BaseLock);
  while Todo <> nil do
  begin
    { the best one that is left }
    Best := 0;
    for I := 1 to High(Todo) do
      if (Todo[I].FPriority > Todo[Best].FPriority) or
        ((Todo[I].FPriority = Todo[Best].FPriority) and
        (Todo[I].FOrder > Todo[Best].FOrder)) then
        Best := I;
    F := Todo[Best];
    Delete(Todo, Best, 1);
    EnterCriticalSection(BaseLock);
    { it can be gone, if another one has called it }
    I := High(Finalizers);
    while (I >= 0) and (Finalizers[I] <> F) do
      Dec(I);
    LeaveCriticalSection(BaseLock);
    if I >= 0 then
      { an error in one must not stop the others }
      try
        if F.FPid = CurrentPid then
          F.FProc();
      except
        on E: Exception do
          PrintExc(E);
      end;
    { its owner may have freed it by calling it }
    RemoveFinalizer(F);
  end;
end;

{ ---- memory after a fork ---- }

{$IFDEF UNIX}
{ Another thread may have been inside of the heap of Free Pascal when the
  process was forked, and its lock would stay closed. The C library takes
  care of forks, so the child uses its malloc from then on. What was
  allocated before is not given back. }

const
  C_BLOCK_MARK = QWord($6D705F6D616C6C63);

type
  PCBlock = ^TCBlock;
  TCBlock = record
    Mark, Check: QWord;
    Size: PtrUInt;
    Fill: PtrUInt;
  end;

var
  OldManager: TMemoryManager;

function c_malloc(Size: PtrUInt): Pointer; cdecl; external 'c' name 'malloc';
procedure c_free(P: Pointer); cdecl; external 'c' name 'free';
function c_realloc(P: Pointer; Size: PtrUInt): Pointer; cdecl;
  external 'c' name 'realloc';

function IsCBlock(P: Pointer): Boolean;
{ the block header stands before the memory }
var
  B: PCBlock;
begin
  B := PCBlock(P - SizeOf(TCBlock));
  { the check depends on the address, so copied data does not pass }
  Result := (B^.Mark = C_BLOCK_MARK) and
    (B^.Check = QWord(PtrUInt(B)) xor C_BLOCK_MARK);
end;

function CGetMem(Size: PtrUInt): Pointer;
var
  B: PCBlock;
begin
  B := c_malloc(Size + SizeOf(TCBlock));
  if B = nil then
    { the error of Free Pascal for a full heap }
    RunError(203);
  B^.Mark := C_BLOCK_MARK;
  B^.Check := QWord(PtrUInt(B)) xor C_BLOCK_MARK;
  B^.Size := Size;
  { the caller gets what comes after the header }
  Result := Pointer(B) + SizeOf(TCBlock);
end;

function CFreeMem(P: Pointer): PtrUInt;
var
  B: PCBlock;
begin
  Result := 0;
  { a block from before the fork is just left }
  if (P = nil) or not IsCBlock(P) then
    Exit;
  B := PCBlock(P - SizeOf(TCBlock));
  Result := B^.Size;
  { so a second free is noticed }
  B^.Mark := 0;
  c_free(B);
end;

function CFreeMemSize(P: Pointer; Size: PtrUInt): PtrUInt;
begin
  Result := CFreeMem(P);
end;

function CAllocMem(Size: PtrUInt): Pointer;
begin
  Result := CGetMem(Size);
  FillChar(Result^, Size, 0);
end;

function CMemSize(P: Pointer): PtrUInt;
begin
  if IsCBlock(P) then
    Result := PCBlock(P - SizeOf(TCBlock))^.Size
  else
    Result := OldManager.MemSize(P);
end;

function CReAllocMem(var P: Pointer; Size: PtrUInt): Pointer;
var
  B: PCBlock;
  Old: PtrUInt;
begin
  if Size = 0 then
  begin
    { size 0 means to free it }
    CFreeMem(P);
    P := nil;
  end
  else if P = nil then
    P := CGetMem(Size)
  else if IsCBlock(P) then
  begin
    B := c_realloc(P - SizeOf(TCBlock), Size + SizeOf(TCBlock));
    if B = nil then
      RunError(203);
    { it may have moved, so the check changes too }
    B^.Check := QWord(PtrUInt(B)) xor C_BLOCK_MARK;
    B^.Size := Size;
    P := Pointer(B) + SizeOf(TCBlock);
  end
  else
  begin
    { an old block: copy it to the heap of C }
    Old := OldManager.MemSize(P);
    if Old > Size then
      Old := Size;
    Result := CGetMem(Size);
    Move(P^, Result^, Old);
    P := Result;
  end;
  Result := P;
end;

procedure NoThreadHook;
begin
end;

procedure UseCHeap;
var
  M: TMemoryManager;
begin
  { its size function is still needed for old blocks }
  GetMemoryManager(OldManager);
  M := OldManager;
  M.Getmem := @CGetMem;
  M.Freemem := @CFreeMem;
  M.FreememSize := @CFreeMemSize;
  M.AllocMem := @CAllocMem;
  M.ReAllocMem := @CReAllocMem;
  M.MemSize := @CMemSize;
  { the old hooks would use the heap of Free Pascal }
  M.InitThread := @NoThreadHook;
  M.DoneThread := @NoThreadHook;
  SetMemoryManager(M);
end;
{$ENDIF}

procedure InitBase;
begin
  InitCriticalSection(BaseLock);
end;

procedure DoneBase;
begin
  if Logger <> nil then
  begin
    if StderrHandler <> nil then
      { the logger lives longer than its handler }
      Logger.RemoveHandler(StderrHandler);
    StderrHandler.Free;
    StderrFormat.Free;
  end;
end;
