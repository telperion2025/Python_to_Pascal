unit MicroPyEngine;

{ MicroPyEngine - the interpreter MicroPython as a TPyEngine.

  MicroPython 1.29.0 (MIT, see LICENSE-micropython.txt) is linked into the
  program, which needs no other file and no Python on the computer. How to
  use it is in the header of the unit PyEngine.

  Before a program with this unit can be compiled, compile MicroPython once
  with a C compiler (gcc or clang; on Windows the gcc of MinGW-w64):

    sh src/build_micropython.sh

  That makes lib/<cpu>-<os>/micropython.o beside this unit, from the C
  sources in the directory micropython. Without it the compiler can still
  compile this unit, but no program: the linker "cannot find" that file.

  What this Python is
  - The language of Python 3.4 with much of what came later (f-strings,
    async and await, :=). There is no match statement, a dict does not keep
    its order, upper() and lower() change only ASCII letters, there is no
    function format() (str.format and f-strings are there), and a class can
    have only one built-in class among its bases, except for exceptions.
    https://docs.micropython.org/en/latest/genrst/ lists the differences.
  - Modules of its own: array, builtins, cmath, collections, errno, gc, io,
    math, micropython, struct, sys. Others come from units of this library
    (PyLibRe, PyLibSqlite3, PyLibDecimal), from the program (TPyEngine.
    Module) or from files (SearchPath). open() is not there.

  - Floats are printed as CPython prints them. In "%.20g" and the like,
    digits after the 17th may differ.

  Notes
  - There can be one TMicroPyEngine at a time; create the next after freeing
    the first.
  - More than one thread may use the engine. One of them runs at a time, and
    the others wait; so do those that free the last TPyValue of an object.
  - Memory: the heap of Python starts with HeapSize bytes and grows up to
    MaxHeap, after which there is a MemoryError. A recursion without end is
    a RuntimeError.
  - Floating-point exceptions are off while Python code runs and as the
    program has them in the Pascal functions it calls. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, PyTypes, PyErrors, Json, PyEngine;

const
  cDefaultHeap = 1024 * 1024;
  cDefaultMaxHeap = 256 * 1024 * 1024;

type
  { an object pointer of MicroPython }
  TMpObj = Pointer;

  TMicroPyEngine = class(TPyEngine)
  private
    FHeap: Pointer;
    FReady: Boolean;
    { the calls into MicroPython that are running }
    FDepth: Integer;
    FMask: TFPUExceptionMask;
    FRefs: TObject;
    { what the last callback gave to C }
    FLine: string;
    FFileText: RawByteString;
    procedure Enter(Frame: Pointer);
    procedure RestoreMask;
    procedure Leave;
    procedure Check(Status: Integer; Error: TMpObj);
    procedure RaiseError(Error: TMpObj);
    function ToObj(const V: TPyValue): TMpObj;
    function FromObj(O: TMpObj; Depth: Integer = 0): TPyValue;
    function ArgList(const Args: array of TPyValue): TMpObj;
    procedure FreeRefs;
  protected
    function Run(const Source, FileName: string; Mode: TPyRunMode;
      const InModule: TPyValue): TPyValue; override;
    function NewModule(const Name: string): TPyValue; override;
    function NewFunction(Id: Integer; const Name: string): TPyValue;
      override;
    function NewClass(Id: Integer; C: TPyClass): TPyValue; override;
    procedure PathChanged; override;
  public
    constructor Create(HeapSize: SizeUInt = cDefaultHeap;
      MaxHeap: SizeUInt = cDefaultMaxHeap);
    destructor Destroy; override;
    procedure Interrupt; override;
    procedure Collect; override;
    function Version: string; override;
    { bytes of the Python heap that are in use }
    function HeapUsed: SizeUInt;
    function GetAttr(const V: TPyValue; const Name: string): TPyValue;
      override;
    procedure SetAttr(const V: TPyValue; const Name: string;
      const Value: TPyValue); override;
    function CallValue(const F: TPyValue; const Args: array of TPyValue;
      const KwNames: array of string;
      const KwValues: array of TPyValue): TPyValue; override;
    function Subscript(const V, Key: TPyValue): TPyValue; override;
    function TextOf(const V: TPyValue; AsRepr: Boolean): string; override;
    function TypeNameOf(const V: TPyValue): string; override;
    function IsCallable(const V: TPyValue): Boolean; override;
    function Builtin(const Name: string): TPyValue; override;
    function MainModule: TPyValue; override;
  end;

implementation

{$PACKRECORDS C}

{$IFDEF WINDOWS}
  {$IFDEF CPUX86_64}{$L lib/x86_64-win64/micropython.o}
  {$ELSE}{$FATAL MicroPyEngine does not support this processor}{$ENDIF}
{$ENDIF}
{$IFDEF LINUX}
  {$IFDEF CPUX86_64}{$L lib/x86_64-linux/micropython.o}{$ENDIF}
  {$IFDEF CPUAARCH64}{$L lib/aarch64-linux/micropython.o}{$ENDIF}
{$ENDIF}
{$IFDEF DARWIN}
  {$IFDEF CPUX86_64}{$L lib/x86_64-darwin/micropython.o}{$ENDIF}
  {$IFDEF CPUAARCH64}{$L lib/aarch64-darwin/micropython.o}{$ENDIF}
{$ENDIF}

{ ---- pasmp.h ---- }

type
  PMpObj = ^TMpObj;

  TPasInfo = record
    Kind, Pad: LongInt;
    I: Int64;
    F: Double;
    P: PChar;
    Len: SizeUInt;
  end;

  TPasCallbacks = record
    Call: function(Func: LongInt; Self_: Pointer; NArgs, NKw: SizeUInt;
      Args: PMpObj; Res: PMpObj): LongInt; cdecl;
    Make: function(Cls: LongInt; Wrapper: TMpObj; NArgs, NKw: SizeUInt;
      Args: PMpObj; Pas: PPointer; Res: PMpObj): LongInt; cdecl;
    Op: function(Op: LongInt; Pas: Pointer; A, B: TMpObj;
      Res: PMpObj): LongInt; cdecl;
    Attr: function(Pas: Pointer; Name: PChar; Len: SizeUInt; Store: LongInt;
      Value: TMpObj; Res: PMpObj): LongInt; cdecl;
    Release: procedure(Pas: Pointer); cdecl;
    Write: procedure(Fd: LongInt; Text: PChar; Len: SizeUInt); cdecl;
    ReadLine: function(Text: PPChar; Len: PSizeUInt; Res: PMpObj): LongInt;
      cdecl;
    Stat: function(Path: PChar): LongInt; cdecl;
    Load: function(Path: PChar; Text: PPChar; Len: PSizeUInt;
      Res: PMpObj): LongInt; cdecl;
    Alloc: function(Size: SizeUInt): Pointer; cdecl;
    Dealloc: procedure(P: Pointer); cdecl;
    FloatRepr: function(Value: Double; Buf: PChar; Size: LongInt): LongInt;
      cdecl;
  end;

const
  PK_NONE = 0;
  PK_BOOL = 1;
  PK_INT = 2;
  PK_BIGINT = 3;
  PK_FLOAT = 4;
  PK_STR = 5;
  PK_BYTES = 6;
  PK_BYTEARRAY = 7;
  PK_TUPLE = 8;
  PK_LIST = 9;
  PK_DICT = 10;
  PK_NATIVE = 11;

  PO_REVERSED = 64;

  CLASS_CALL = 1;
  CLASS_ITER = 2;
  CLASS_MAKE = 4;

function pasmp_init(constref CB: TPasCallbacks; Heap: Pointer; Size,
  MaxSize: SizeUInt; StackTop: Pointer; StackLimit: SizeUInt): LongInt;
  cdecl; external;
procedure pasmp_deinit; cdecl; external;
procedure pasmp_enter(StackTop: Pointer; StackLimit: SizeUInt); cdecl;
  external;
procedure pasmp_interrupt; cdecl; external;
function pasmp_heap_used: SizeUInt; cdecl; external;
function pasmp_collect(Res: PMpObj): LongInt; cdecl; external;
function pasmp_version: PChar; cdecl; external;
function pasmp_exec(Text: PChar; Len: SizeUInt; FileName: PChar;
  Mode: LongInt; Module: TMpObj; Res: PMpObj): LongInt; cdecl; external;
function pasmp_set_path(List: TMpObj; Res: PMpObj): LongInt; cdecl;
  external;
function pasmp_ref(O: TMpObj; Ref: PLongInt; Res: PMpObj): LongInt; cdecl;
  external;
procedure pasmp_unref(Ref: LongInt); cdecl; external;
function pasmp_deref(Ref: LongInt): TMpObj; cdecl; external;
function pasmp_describe(O: TMpObj; out Info: TPasInfo;
  Res: PMpObj): LongInt; cdecl; external;
function pasmp_item(O: TMpObj; Index: SizeUInt): TMpObj; cdecl; external;
function pasmp_dict_next(O: TMpObj; Pos: PSizeUInt; Key,
  Value: PMpObj): LongInt; cdecl; external;
function pasmp_none: TMpObj; cdecl; external;
function pasmp_bool(V: LongInt): TMpObj; cdecl; external;
function pasmp_new_int(V: Int64; Res: PMpObj): LongInt; cdecl; external;
function pasmp_new_bigint(Digits: PChar; Len: SizeUInt;
  Res: PMpObj): LongInt; cdecl; external;
function pasmp_new_float(V: Double; Res: PMpObj): LongInt; cdecl; external;
function pasmp_new_str(P: PChar; Len: SizeUInt; Res: PMpObj): LongInt;
  cdecl; external;
function pasmp_new_bytes(P: PChar; Len: SizeUInt; IsArray: LongInt;
  Res: PMpObj): LongInt; cdecl; external;
function pasmp_new_seq(Len: SizeUInt; IsList: LongInt; Res: PMpObj): LongInt;
  cdecl; external;
procedure pasmp_set_item(Seq: TMpObj; Index: SizeUInt; Item: TMpObj); cdecl;
  external;
function pasmp_new_dict(Len: SizeUInt; Res: PMpObj): LongInt; cdecl;
  external;
function pasmp_dict_store(Dict, Key, Value: TMpObj; Res: PMpObj): LongInt;
  cdecl; external;
function pasmp_builtin(Name: PChar; Res: PMpObj): LongInt; cdecl; external;
function pasmp_main: TMpObj; cdecl; external;
function pasmp_getattr(O: TMpObj; Name: PChar; Res: PMpObj): LongInt; cdecl;
  external;
function pasmp_setattr(O: TMpObj; Name: PChar; Value: TMpObj;
  Res: PMpObj): LongInt; cdecl; external;
function pasmp_getitem(O, Key: TMpObj; Res: PMpObj): LongInt; cdecl;
  external;
function pasmp_call(Fun, Args, KwArgs: TMpObj; Res: PMpObj): LongInt; cdecl;
  external;
function pasmp_text(O: TMpObj; AsRepr: LongInt; Res: PMpObj): LongInt; cdecl;
  external;
function pasmp_type_name(O: TMpObj): PChar; cdecl; external;
function pasmp_traceback(Exc: TMpObj; Res: PMpObj): LongInt; cdecl; external;
function pasmp_callable(O: TMpObj): LongInt; cdecl; external;
function pasmp_new_module(Name: PChar; Res: PMpObj): LongInt; cdecl;
  external;
function pasmp_new_func(Func: LongInt; Name: PChar; Cls: TMpObj;
  Res: PMpObj): LongInt; cdecl; external;
function pasmp_new_class(Id: LongInt; Name: PChar; Flags: LongInt;
  Res: PMpObj): LongInt; cdecl; external;
function pasmp_class_add(Cls: TMpObj; Name: PChar; Value: TMpObj;
  Res: PMpObj): LongInt; cdecl; external;
function pasmp_new_native(Cls: TMpObj; Pas: Pointer; Res: PMpObj): LongInt;
  cdecl; external;

{ ---- references ---- }

type
  { a Python object that Pascal holds; the engine has a list of them }
  TMicroPyRef = class(TInterfacedObject, IPyRef)
  public
    Owner: TMicroPyEngine;
    Slot: LongInt;
    Before, After: TMicroPyRef;
    destructor Destroy; override;
    function Engine: TPyEngine;
  end;

var
  { the engine that there is }
  Current: TMicroPyEngine = nil;
  { held by the thread that uses the engine }
  Lock: TRTLCriticalSection;

destructor TMicroPyRef.Destroy;
begin
  EnterCriticalSection(Lock);
  try
    if Owner <> nil then
    begin
      pasmp_unref(Slot);
      if Before <> nil then
        Before.After := After
      else
        Owner.FRefs := After;
      if After <> nil then
        After.Before := Before;
    end;
  finally
    LeaveCriticalSection(Lock);
  end;
  inherited Destroy;
end;

function TMicroPyRef.Engine: TPyEngine;
begin
  Result := Owner;
end;

{ ---- values ---- }

function TMicroPyEngine.ToObj(const V: TPyValue): TMpObj;
var
  Error, Item, Key: TMpObj;
  Id, I: Integer;
  Cls: TPyValue;
begin
  Result := nil;
  Error := nil;
  case V.Kind of
    pvMissing, pvNone:
      Result := pasmp_none;
    pvBool:
      Result := pasmp_bool(Ord(V.I <> 0));
    pvInt:
      Check(pasmp_new_int(V.I, @Result), Result);
    pvBigInt:
      Check(pasmp_new_bigint(PChar(V.S), Length(V.S), @Result), Result);
    pvFloat:
      Check(pasmp_new_float(V.F, @Result), Result);
    pvStr:
      Check(pasmp_new_str(PChar(V.S), Length(V.S), @Result), Result);
    pvBytes, pvByteArray:
      Check(pasmp_new_bytes(PChar(V.S), Length(V.S),
        Ord(V.Kind = pvByteArray), @Result), Result);
    pvTuple, pvList:
      begin
        Check(pasmp_new_seq(Length(V.Items), Ord(V.Kind = pvList), @Result),
          Result);
        for I := 0 to High(V.Items) do
        begin
          Item := ToObj(V.Items[I]);
          pasmp_set_item(Result, I, Item);
        end;
      end;
    pvDict:
      begin
        Check(pasmp_new_dict(Length(V.Items) div 2, @Result), Result);
        for I := 0 to Length(V.Items) div 2 - 1 do
        begin
          Key := ToObj(V.Items[2 * I]);
          Item := ToObj(V.Items[2 * I + 1]);
          Check(pasmp_dict_store(Result, Key, Item, @Error), Error);
        end;
      end;
    pvObject:
      begin
        if V.Obj.Wrapper <> nil then
          Exit(V.Obj.Wrapper);
        Id := ClassId(TPyObjectClass(V.Obj.ClassType));
        Cls := ClassValue(Id);
        Item := pasmp_deref((Cls.Ref as TMicroPyRef).Slot);
        Check(pasmp_new_native(Item, V.Obj, @Result), Result);
        { the reference that Python has, until Released }
        (V.Obj as IInterface)._AddRef;
        V.Obj.Wrapper := Result;
      end;
    pvRef:
      begin
        if (V.Ref as IPyRef).Engine <> Self then
        begin
          RestoreMask;
          raise EPyRuntimeError.Create(
            'the object belongs to a Python engine that is gone');
        end;
        Result := pasmp_deref((V.Ref as TMicroPyRef).Slot);
      end;
  end;
end;

function TMicroPyEngine.FromObj(O: TMpObj; Depth: Integer): TPyValue;
var
  Info: TPasInfo;
  Error, Item, Key: TMpObj;
  Pos: SizeUInt;
  I, N: Integer;
  Text: string;
  R: TMicroPyRef;
begin
  if Depth > 200 then
  begin
    RestoreMask;
    raise EPyValueError.Create('the value contains itself, or too much');
  end;
  Error := nil;
  Check(pasmp_describe(O, Info, @Error), Error);
  case Info.Kind of
    PK_NONE:
      Result := PyEngine.PyNone;
    PK_BOOL:
      Result := PyEngine.PyBool(Info.I <> 0);
    PK_INT:
      Result := PyEngine.PyInt(Info.I);
    PK_BIGINT:
      begin
        SetString(Text, Info.P, Info.Len);
        Result := PyEngine.PyIntText(Text);
      end;
    PK_FLOAT:
      Result := PyEngine.PyFloat(Info.F);
    PK_STR, PK_BYTES, PK_BYTEARRAY:
      begin
        SetString(Text, Info.P, Info.Len);
        if Info.Kind = PK_STR then
          Result := PyEngine.PyStr(Text)
        else if Info.Kind = PK_BYTES then
          Result := PyEngine.PyBytes(Text)
        else
          Result := PyEngine.PyByteArray(Text);
      end;
    PK_TUPLE, PK_LIST:
      begin
        if Info.Kind = PK_LIST then
          Result := PyEngine.PyList([])
        else
          Result := PyEngine.PyTuple([]);
        SetLength(Result.Items, Info.Len);
        for I := 0 to High(Result.Items) do
        begin
          Item := pasmp_item(O, I);
          Result.Items[I] := FromObj(Item, Depth + 1);
        end;
      end;
    PK_DICT:
      begin
        Result := PyEngine.PyDict([]);
        SetLength(Result.Items, 2 * Info.Len);
        Pos := 0;
        N := 0;
        Key := nil;
        Item := nil;
        while (N < Length(Result.Items)) and
          (pasmp_dict_next(O, @Pos, @Key, @Item) <> 0) do
        begin
          Result.Items[N] := FromObj(Key, Depth + 1);
          Result.Items[N + 1] := FromObj(Item, Depth + 1);
          Inc(N, 2);
        end;
      end;
    PK_NATIVE:
      Result := PyEngine.PyObj(TPyObject(Info.P));
  else
    R := TMicroPyRef.Create;
    Result := Default(TPyValue);
    Result.Kind := pvRef;
    Result.Ref := R;
    Check(pasmp_ref(O, @R.Slot, @Error), Error);
    R.Owner := Self;
    R.After := TMicroPyRef(FRefs);
    if R.After <> nil then
      R.After.Before := R;
    FRefs := R;
  end;
end;

function TMicroPyEngine.ArgList(const Args: array of TPyValue): TMpObj;
var
  I: Integer;
  Item: TMpObj;
begin
  Result := nil;
  Check(pasmp_new_seq(Length(Args), 1, @Result), Result);
  for I := 0 to High(Args) do
  begin
    Item := ToObj(Args[I]);
    pasmp_set_item(Result, I, Item);
  end;
end;

{ ---- errors ---- }

procedure TMicroPyEngine.Check(Status: Integer; Error: TMpObj);
begin
  if Status <> 0 then
    RaiseError(Error);
end;

procedure TMicroPyEngine.RaiseError(Error: TMpObj);
var
  E: EPythonError;
  Text: TMpObj;
  V: TPyValue;
begin
  E := EPythonError.Create('');
  try
    E.TypeName := pasmp_type_name(Error);
    Text := nil;
    { without memory there is no text }
    if pasmp_text(Error, 0, @Text) = 0 then
    begin
      V := FromObj(Text);
      E.Message := V.S;
    end;
    if pasmp_traceback(Error, @Text) = 0 then
    begin
      V := FromObj(Text);
      E.Traceback := V.S;
    end;
    E.Exc := FromObj(Error);
  except
    on Inner: EPythonError do
      { E without what could not be made };
  end;
  { Windows gives the handler the mask of the raise statement }
  RestoreMask;
  raise E;
end;

{ ---- calls into MicroPython ---- }

{ Frame: the frame of the caller. The collector looks for objects from there
  down, so all object pointers have to be in locals of that routine or of
  those that it calls. }
procedure TMicroPyEngine.Enter(Frame: Pointer);
var
  Room: PtrUInt;
begin
  EnterCriticalSection(Lock);
  if not FReady then
  begin
    LeaveCriticalSection(Lock);
    raise EPyRuntimeError.Create('the Python engine has not started');
  end;
  if FDepth = 0 then
  begin
    { leave a part of the stack to the Pascal functions that Python calls }
    Room := 0;
    if PtrUInt(Frame) > PtrUInt(StackBottom) then
      Room := PtrUInt(Frame) - PtrUInt(StackBottom);
    if (Room = 0) or (Room > 8 * 1024 * 1024) then
      Room := 8 * 1024 * 1024;
    pasmp_enter(Frame, Room div 2);
    FMask := Math.GetExceptionMask;
  end;
  Inc(FDepth);
  Math.SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide,
    exOverflow, exUnderflow, exPrecision]);
end;

{ The exceptions that C code left pending are cleared first, or the next one
  in Pascal would be taken for them. }
procedure TMicroPyEngine.RestoreMask;
begin
  Math.ClearExceptions(False);
  {$IFDEF CPUX86_64}
  SetMXCSR(GetMXCSR and not DWord($3F));
  {$ENDIF}
  Math.SetExceptionMask(FMask);
end;

procedure TMicroPyEngine.Leave;
begin
  Dec(FDepth);
  RestoreMask;
  LeaveCriticalSection(Lock);
end;

{ ---- calls from MicroPython ---- }

{ A callback runs with the exception mask of the program; C has the one of
  the C code meanwhile. }
procedure BeginPascal(out C: TFPUExceptionMask);
begin
  C := Math.GetExceptionMask;
  Current.RestoreMask;
end;

procedure EndPascal(const C: TFPUExceptionMask);
begin
  Math.SetExceptionMask(C);
end;

{ the exception object for E in Res^; the status of a callback }
function Failed(E: Exception; Res: PMpObj): LongInt;
var
  V: TPyValue;
begin
  try
    V := Current.ErrorValue(E);
    Res^ := Current.ToObj(V);
  except
    { such as a MemoryError while making the exception }
    on E2: EPythonError do
      if E2.Exc.Kind = pvRef then
        Res^ := pasmp_deref((E2.Exc.Ref as TMicroPyRef).Slot)
      else if pasmp_builtin('MemoryError', Res) <> 0 then
        { then Res^ is the exception of that };
    on E2: Exception do
      if pasmp_builtin('RuntimeError', Res) <> 0 then
        { likewise };
  end;
  Result := 1;
end;

procedure TakeArgs(NArgs, NKw: SizeUInt; Args: PMpObj; out Items,
  KwValues: TPyValueArray; out KwNames: TStringArray);
var
  I: Integer;
begin
  Items := nil;
  KwValues := nil;
  KwNames := nil;
  SetLength(Items, NArgs);
  for I := 0 to High(Items) do
    Items[I] := Current.FromObj(Args[I]);
  SetLength(KwNames, NKw);
  SetLength(KwValues, NKw);
  for I := 0 to High(KwNames) do
  begin
    KwNames[I] := Current.FromObj(Args[NArgs + 2 * I]).S;
    KwValues[I] := Current.FromObj(Args[NArgs + 2 * I + 1]);
  end;
end;

function CallCallback(Func: LongInt; Self_: Pointer; NArgs, NKw: SizeUInt;
  Args: PMpObj; Res: PMpObj): LongInt; cdecl;
var
  C: TFPUExceptionMask;
  Items, KwValues: TPyValueArray;
  KwNames: TStringArray;
  V: TPyValue;
begin
  BeginPascal(C);
  try
    TakeArgs(NArgs, NKw, Args, Items, KwValues, KwNames);
    V := Current.CallFunc(Func, TPyObject(Self_), Items, KwValues, KwNames);
    Res^ := Current.ToObj(V);
    Result := 0;
  except
    on E: Exception do
      Result := Failed(E, Res);
  end;
  EndPascal(C);
end;

function MakeCallback(Cls: LongInt; Wrapper: TMpObj; NArgs, NKw: SizeUInt;
  Args: PMpObj; Pas: PPointer; Res: PMpObj): LongInt; cdecl;
var
  C: TFPUExceptionMask;
  Items, KwValues: TPyValueArray;
  KwNames: TStringArray;
  O: TPyObject;
begin
  BeginPascal(C);
  try
    TakeArgs(NArgs, NKw, Args, Items, KwValues, KwNames);
    O := Current.CreateObject(Cls, Items, KwValues, KwNames);
    (O as IInterface)._AddRef;
    O.Wrapper := Wrapper;
    Pas^ := O;
    Result := 0;
  except
    on E: Exception do
      Result := Failed(E, Res);
  end;
  EndPascal(C);
end;

function DoOp(Op: TPyOp; Reversed: Boolean; O: TPyObject; A, B: TMpObj;
  out R: TPyValue): Boolean;
var
  V, W: TPyValue;
begin
  R := PyEngine.PyNone;
  case Op of
    opRepr:
      begin
        R := O.Repr;
        Result := True;
      end;
    opStr:
      begin
        R := O.ToString;
        Result := True;
      end;
    opIter:
      begin
        R := O.Iter;
        Result := True;
      end;
    opNext:
      Result := O.Next(R);
    opGetItem:
      begin
        V := Current.FromObj(A);
        Result := O.GetItem(V, R);
      end;
    opSetItem:
      begin
        V := Current.FromObj(A);
        W := Current.FromObj(B);
        Result := O.SetItem(V, W);
      end;
    opDelItem:
      begin
        V := Current.FromObj(A);
        Result := O.DelItem(V);
      end;
    opLen, opBool, opHash, opInt, opFloat, opNeg, opPos, opAbs, opInvert:
      Result := O.Unary(Op, R);
  else
    V := Current.FromObj(A);
    Result := O.Binary(Op, V, Reversed, R);
  end;
end;

function OpCallback(Op: LongInt; Pas: Pointer; A, B: TMpObj;
  Res: PMpObj): LongInt; cdecl;
var
  C: TFPUExceptionMask;
  R: TPyValue;
  { a reference of its own, for the operation may drop the last other one }
  Hold: IInterface;
begin
  BeginPascal(C);
  try
    Hold := TPyObject(Pas);
    if DoOp(TPyOp(Op and (PO_REVERSED - 1)), Op and PO_REVERSED <> 0,
      TPyObject(Pas), A, B, R) then
    begin
      Res^ := Current.ToObj(R);
      Result := 0;
    end
    else
      Result := 2;
    if Hold <> nil then
      Hold := nil;
  except
    on E: Exception do
      Result := Failed(E, Res);
  end;
  EndPascal(C);
end;

function AttrCallback(Pas: Pointer; Name: PChar; Len: SizeUInt;
  Store: LongInt; Value: TMpObj; Res: PMpObj): LongInt; cdecl;
var
  C: TFPUExceptionMask;
  V: TPyValue;
  S: string;
begin
  BeginPascal(C);
  try
    SetString(S, Name, Len);
    Result := 2;
    case Store of
      0:
        if TPyObject(Pas).GetAttr(S, V) then
        begin
          Res^ := Current.ToObj(V);
          Result := 0;
        end;
      1:
        begin
          V := Current.FromObj(Value);
          if TPyObject(Pas).SetAttr(S, V) then
            Result := 0;
        end;
    end;
  except
    on E: Exception do
      Result := Failed(E, Res);
  end;
  EndPascal(C);
end;

procedure ReleaseCallback(Pas: Pointer); cdecl;
var
  C: TFPUExceptionMask;
  Hold: IInterface;
begin
  BeginPascal(C);
  try
    TPyObject(Pas).Wrapper := nil;
    Hold := TPyObject(Pas);
    { the reference that Python had, and then the last one }
    Hold._Release;
    Hold := nil;
  except
    { a destructor that fails has nobody to tell, as __del__ in Python }
  end;
  EndPascal(C);
end;

procedure WriteCallback(Fd: LongInt; Text: PChar; Len: SizeUInt); cdecl;
var
  C: TFPUExceptionMask;
  S: string;
begin
  BeginPascal(C);
  try
    SetString(S, Text, Len);
    Current.Output(S, Fd = 2);
  except
    { print() cannot fail }
  end;
  EndPascal(C);
end;

function ReadLineCallback(Text: PPChar; Len: PSizeUInt;
  Res: PMpObj): LongInt; cdecl;
var
  C: TFPUExceptionMask;
begin
  BeginPascal(C);
  try
    if Current.Input(Current.FLine) then
    begin
      Text^ := PChar(Current.FLine);
      Len^ := Length(Current.FLine);
      Result := 0;
    end
    else
      Result := 2;
  except
    on E: Exception do
      Result := Failed(E, Res);
  end;
  EndPascal(C);
end;

function StatCallback(Path: PChar): LongInt; cdecl;
var
  C: TFPUExceptionMask;
begin
  BeginPascal(C);
  try
    Result := Current.PathKind(Path);
  except
    Result := 0;
  end;
  EndPascal(C);
end;

function LoadCallback(Path: PChar; Text: PPChar; Len: PSizeUInt;
  Res: PMpObj): LongInt; cdecl;
var
  C: TFPUExceptionMask;
begin
  BeginPascal(C);
  try
    Current.FFileText := Current.LoadFile(Path);
    Text^ := PChar(Current.FFileText);
    Len^ := Length(Current.FFileText);
    Result := 0;
  except
    on E: Exception do
      Result := Failed(E, Res);
  end;
  EndPascal(C);
end;

function AllocCallback(Size: SizeUInt): Pointer; cdecl;
begin
  try
    Result := GetMem(Size);
  except
    Result := nil;
  end;
end;

procedure DeallocCallback(P: Pointer); cdecl;
begin
  FreeMem(P);
end;

function FloatReprCallback(Value: Double; Buf: PChar;
  Size: LongInt): LongInt; cdecl;
var
  C: TFPUExceptionMask;
  Text: string;
begin
  Result := 0;
  BeginPascal(C);
  try
    Text := Json.PythonFloatRepr(Value);
    if Length(Text) < Size then
    begin
      Move(PChar(Text)^, Buf^, Length(Text) + 1);
      Result := Length(Text);
    end;
  except
    { 0: the text of MicroPython itself }
  end;
  EndPascal(C);
end;

{ ---- TMicroPyEngine ---- }

constructor TMicroPyEngine.Create(HeapSize, MaxHeap: SizeUInt);
var
  CB: TPasCallbacks;
  Mask: TFPUExceptionMask;
  Status: LongInt;
begin
  inherited Create;
  if HeapSize < 65536 then
    HeapSize := 65536;
  EnterCriticalSection(Lock);
  try
    if Current <> nil then
      raise EPyRuntimeError.Create(
        'there is a TMicroPyEngine already; free it first');
    FHeap := GetMem(HeapSize);
    CB.Call := @CallCallback;
    CB.Make := @MakeCallback;
    CB.Op := @OpCallback;
    CB.Attr := @AttrCallback;
    CB.Release := @ReleaseCallback;
    CB.Write := @WriteCallback;
    CB.ReadLine := @ReadLineCallback;
    CB.Stat := @StatCallback;
    CB.Load := @LoadCallback;
    CB.Alloc := @AllocCallback;
    CB.Dealloc := @DeallocCallback;
    CB.FloatRepr := @FloatReprCallback;
    Current := Self;
    Mask := Math.SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide,
      exOverflow, exUnderflow, exPrecision]);
    Status := pasmp_init(CB, FHeap, HeapSize, MaxHeap, get_frame, 65536);
    Math.SetExceptionMask(Mask);
    if Status <> 0 then
      raise EPyMemoryError.Create('MicroPython does not start');
    FReady := True;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure TMicroPyEngine.FreeRefs;
var
  R: TMicroPyRef;
begin
  R := TMicroPyRef(FRefs);
  FRefs := nil;
  while R <> nil do
  begin
    R.Owner := nil;
    R := R.After;
  end;
end;

destructor TMicroPyEngine.Destroy;
begin
  if FReady then
  begin
    { the names and classes of the program; their references are still good }
    Clear;
    Enter(get_frame);
    try
      { frees the Pascal objects that Python holds }
      pasmp_deinit;
      FreeRefs;
      FReady := False;
    finally
      Leave;
    end;
  end;
  if Current = Self then
    Current := nil;
  FreeMem(FHeap);
  inherited Destroy;
end;

procedure TMicroPyEngine.Interrupt;
begin
  if FDepth > 0 then
    pasmp_interrupt;
end;

procedure TMicroPyEngine.Collect;
var
  Error: TMpObj;
begin
  Enter(get_frame);
  try
    Error := nil;
    Check(pasmp_collect(@Error), Error);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.Version: string;
begin
  Result := 'MicroPython ' + pasmp_version;
end;

function TMicroPyEngine.HeapUsed: SizeUInt;
begin
  Enter(get_frame);
  try
    Result := pasmp_heap_used;
  finally
    Leave;
  end;
end;

function TMicroPyEngine.Run(const Source, FileName: string; Mode: TPyRunMode;
  const InModule: TPyValue): TPyValue;
var
  M, R: TMpObj;
begin
  Enter(get_frame);
  try
    if InModule.IsMissing then
      M := pasmp_main
    else
      M := ToObj(InModule);
    R := nil;
    Check(pasmp_exec(PChar(Source), Length(Source), PChar(FileName),
      Ord(Mode), M, @R), R);
    Result := FromObj(R);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.NewModule(const Name: string): TPyValue;
var
  R: TMpObj;
begin
  Enter(get_frame);
  try
    R := nil;
    Check(pasmp_new_module(PChar(Name), @R), R);
    Result := FromObj(R);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.NewFunction(Id: Integer;
  const Name: string): TPyValue;
var
  R: TMpObj;
begin
  Enter(get_frame);
  try
    R := nil;
    Check(pasmp_new_func(Id, PChar(Name), nil, @R), R);
    Result := FromObj(R);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.NewClass(Id: Integer; C: TPyClass): TPyValue;
var
  Cls, F, Error: TMpObj;
  Flags: LongInt;
  I: Integer;
  Name: string;
begin
  Enter(get_frame);
  try
    Flags := 0;
    if C.CanCall then
      Flags := Flags or CLASS_CALL;
    if C.CanIterate then
      Flags := Flags or CLASS_ITER;
    if C.CanCreate then
      Flags := Flags or CLASS_MAKE;
    Cls := nil;
    Error := nil;
    Check(pasmp_new_class(Id, PChar(C.Name), Flags, @Cls), Cls);
    for I := 0 to High(C.MethodNames) do
    begin
      Name := C.MethodNames[I];
      F := nil;
      Check(pasmp_new_func(AddFunc(Name, nil, nil), PChar(Name), Cls, @F),
        F);
      Check(pasmp_class_add(Cls, PChar(Name), F, @Error), Error);
    end;
    for I := 0 to High(C.StaticNames) do
    begin
      Name := C.StaticNames[I];
      F := nil;
      Check(pasmp_new_func(AddFunc(Name, C.StaticFuncs[I], nil), PChar(Name),
        nil, @F), F);
      Check(pasmp_class_add(Cls, PChar(Name), F, @Error), Error);
    end;
    for I := 0 to High(C.ValueNames) do
    begin
      F := ToObj(C.Values[I]);
      Check(pasmp_class_add(Cls, PChar(C.ValueNames[I]), F, @Error), Error);
    end;
    Result := FromObj(Cls);
  finally
    Leave;
  end;
end;

procedure TMicroPyEngine.PathChanged;
var
  List, Error: TMpObj;
begin
  Enter(get_frame);
  try
    List := ToObj(PyEngine.PyStrList(SearchPath));
    Error := nil;
    Check(pasmp_set_path(List, @Error), Error);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.GetAttr(const V: TPyValue;
  const Name: string): TPyValue;
var
  O, R: TMpObj;
begin
  Enter(get_frame);
  try
    O := ToObj(V);
    R := nil;
    Check(pasmp_getattr(O, PChar(Name), @R), R);
    Result := FromObj(R);
  finally
    Leave;
  end;
end;

procedure TMicroPyEngine.SetAttr(const V: TPyValue; const Name: string;
  const Value: TPyValue);
var
  O, W, Error: TMpObj;
begin
  Enter(get_frame);
  try
    O := ToObj(V);
    W := ToObj(Value);
    Error := nil;
    Check(pasmp_setattr(O, PChar(Name), W, @Error), Error);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.CallValue(const F: TPyValue;
  const Args: array of TPyValue; const KwNames: array of string;
  const KwValues: array of TPyValue): TPyValue;
var
  Fun, List, Dict, Key, Item, R: TMpObj;
  I: Integer;
begin
  Enter(get_frame);
  try
    Fun := ToObj(F);
    List := ArgList(Args);
    Dict := nil;
    R := nil;
    if Length(KwNames) > 0 then
    begin
      Check(pasmp_new_dict(Length(KwNames), @Dict), Dict);
      for I := 0 to High(KwNames) do
      begin
        Key := ToObj(PyEngine.PyStr(KwNames[I]));
        Item := ToObj(KwValues[I]);
        Check(pasmp_dict_store(Dict, Key, Item, @R), R);
      end;
    end;
    Check(pasmp_call(Fun, List, Dict, @R), R);
    Result := FromObj(R);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.Subscript(const V, Key: TPyValue): TPyValue;
var
  O, K, R: TMpObj;
begin
  Enter(get_frame);
  try
    O := ToObj(V);
    K := ToObj(Key);
    R := nil;
    Check(pasmp_getitem(O, K, @R), R);
    Result := FromObj(R);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.TextOf(const V: TPyValue; AsRepr: Boolean): string;
var
  O, R: TMpObj;
begin
  Enter(get_frame);
  try
    O := ToObj(V);
    R := nil;
    Check(pasmp_text(O, Ord(AsRepr), @R), R);
    Result := FromObj(R).S;
  finally
    Leave;
  end;
end;

function TMicroPyEngine.TypeNameOf(const V: TPyValue): string;
var
  O: TMpObj;
begin
  Enter(get_frame);
  try
    O := ToObj(V);
    Result := pasmp_type_name(O);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.IsCallable(const V: TPyValue): Boolean;
var
  O: TMpObj;
begin
  Enter(get_frame);
  try
    O := ToObj(V);
    Result := pasmp_callable(O) <> 0;
  finally
    Leave;
  end;
end;

function TMicroPyEngine.Builtin(const Name: string): TPyValue;
var
  R: TMpObj;
begin
  Enter(get_frame);
  try
    R := nil;
    Check(pasmp_builtin(PChar(Name), @R), R);
    Result := FromObj(R);
  finally
    Leave;
  end;
end;

function TMicroPyEngine.MainModule: TPyValue;
var
  M: TMpObj;
begin
  Enter(get_frame);
  try
    M := pasmp_main;
    Result := FromObj(M);
  finally
    Leave;
  end;
end;

initialization
  InitCriticalSection(Lock);

finalization
  DoneCriticalSection(Lock);

end.
