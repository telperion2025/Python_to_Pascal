unit ContextLib;

{ ContextLib - Pascal port of Python's contextlib module
  (subset).

  Ported from CPython 3.12 Lib/contextlib.py: the
  AbstractContextManager protocol, ExitStack/_BaseExitStack
  (enter_context, push, callback, pop_all, close, LIFO
  unwinding with suppression and pending-raise semantics),
  closing, suppress (issubclass-based, via the Pascal
  class-parent chain), nullcontext, and chdir. RunContext is a
  documented Pascal-ergonomic helper transliterating the
  with-statement protocol (enter/body/exit with suppression
  and re-raise).

  Documented gaps and adaptations:
  - Generator-based context managers (@contextmanager,
    _GeneratorContextManager) and async variants
    (AsyncExitStack, aclosing) are not ported: Pascal has
    no generator/coroutine machinery to build them on.
  - redirect_stdout(f) is TRedirectStream.Create(
    @Sys.SysStdout, F), and redirect_stderr the same with
    @Sys.SysStderr. The variable is a parameter, so that
    this unit does not need the Sys unit; what writes
    through SysStdout goes to F, and WriteLn does not.
  - ContextDecorator is TDecorated: a procedure and the
    manager that each call runs it in. It takes any
    manager, not only those that Python has made
    decorators.
  - Enter returns a Pointer (the entered value); callbacks
    take a single Pointer argument instead of *args/**kwds.
    Exit callbacks registered with Push receive the
    TContextExcInfo record instead of the CPython
    (exc_type, exc_value, traceback) triple; there is no
    traceback and no exception-group splitting in suppress.
  - When an exit callback raises during unwinding, the new
    exception replaces the pending one and propagates out
    of Exit directly (Pascal has no interpreter exception
    state for the with machinery to re-raise from);
    exception __context__ chaining is not reproduced.
  - EnterContext(nil) raises EContextError with CPython's
    TypeError message for NoneType.
  - chdir raises EContextError with an "[Errno N] <strerror>:
    '<path>'" message where CPython raises an OSError
    subclass (FileNotFoundError and so on). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes;

type
  EContextError = class(Exception);

  TContextExcInfo = record
    HasExc: Boolean;
    ExcClass: TClass;
    ExcClassName: string;
    ExcMessage: string;
    ExcObj: Exception;
  end;

  TAbstractContextManager = class
  public
    function Enter: Pointer; virtual; abstract;
    function Exit(const Exc: TContextExcInfo): Boolean;
      virtual; abstract;
  end;

  TExitFunc = function(const Exc: TContextExcInfo): Boolean
    of object;
  TCallbackProc = procedure(Arg: Pointer) of object;
  TContextBodyProc = procedure(Arg, Entered: Pointer) of object;

  TExitEntryKind = (ekExitFunc, ekCallback, ekManager);

  TExitEntry = record
    Kind: TExitEntryKind;
    ExitFunc: TExitFunc;
    Callback: TCallbackProc;
    Arg: Pointer;
    Manager: TAbstractContextManager;
  end;

  TExitStack = class(TAbstractContextManager)
  private
    FEntries: array of TExitEntry;
    // procedure placeholder removed
    procedure PushEntry(const E: TExitEntry);
  public
    constructor Create;
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
    function EnterContext(
      CM: TAbstractContextManager): Pointer;
    function Push(CM: TAbstractContextManager): TAbstractContextManager;
      overload;
    function Push(Func: TExitFunc): TExitFunc; overload;
    function Callback(Proc: TCallbackProc; Arg: Pointer): TCallbackProc;
    function PopAll: TExitStack;
    procedure Close;
    function Depth: Integer;
  end;

  TClosable = class abstract
  public
    procedure Close; virtual; abstract;
  end;

  TClosing = class(TAbstractContextManager)
  private
    FThing: TClosable;
  public
    constructor Create(Thing: TClosable);
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
    property Thing: TClosable read FThing;
  end;

  TSuppress = class(TAbstractContextManager)
  private
    FClasses: array of TClass;
  public
    constructor Create(const Classes: array of TClass);
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
  end;

  TNullContext = class(TAbstractContextManager)
  private
    FEnterResult: Pointer;
  public
    constructor Create(EnterResult: Pointer = nil);
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
  end;

  { contextlib.chdir: reentrant (a stack of saved
    directories), not thread-safe, as in CPython }
  TChdir = class(TAbstractContextManager)
  private
    FPath: string;
    FOldCwd: array of string;
  public
    constructor Create(const APath: string);
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
    property Path: string read FPath;
  end;

  { a variable that holds a stream, such as
    @Sys.SysStdout }
  PStreamVariable = ^TObject;

  { _RedirectStream, for redirect_stdout and
    redirect_stderr: reentrant. The target stays the
    caller's to free. }
  TRedirectStream = class(TAbstractContextManager)
  private
    FStream: PStreamVariable;
    FNewTarget: TObject;
    { a list of old targets makes this reentrant }
    FOldTargets: array of TObject;
  public
    constructor Create(Stream: PStreamVariable;
      NewTarget: TObject);
    { the new target }
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
  end;

  { ContextDecorator.__call__: Func, which each Call runs
    inside the manager. The manager stays the caller's to
    free. }
  TDecorated = class
  private
    FManager: TAbstractContextManager;
    FFunc: TCallbackProc;
    procedure Body(Arg, Entered: Pointer);
  public
    constructor Create(Manager: TAbstractContextManager;
      Func: TCallbackProc);
    procedure Call(Arg: Pointer = nil);
  end;

function EmptyExcInfo: TContextExcInfo;
function MakeExcInfo(E: Exception): TContextExcInfo;
function IsSubclassOf(C, Sup: TClass): Boolean;

{ Pascal-ergonomic with-statement helper (documented
  addition): Enter, run Body, Exit with suppression or
  re-raise exactly as the with protocol prescribes. }
procedure RunContext(CM: TAbstractContextManager;
  Body: TContextBodyProc; Arg: Pointer);

implementation

function EmptyExcInfo: TContextExcInfo;
begin
  Result.HasExc := False;
  Result.ExcClass := nil;
  Result.ExcClassName := '';
  Result.ExcMessage := '';
  Result.ExcObj := nil;
end;

function MakeExcInfo(E: Exception): TContextExcInfo;
begin
  Result.HasExc := E <> nil;
  if E = nil then
  begin
    Result.ExcClass := nil;
    Result.ExcClassName := '';
    Result.ExcMessage := '';
    Result.ExcObj := nil;
  end
  else
  begin
    Result.ExcClass := E.ClassType;
    Result.ExcClassName := E.ClassName;
    Result.ExcMessage := E.Message;
    Result.ExcObj := E;
  end;
end;

function IsSubclassOf(C, Sup: TClass): Boolean;
var
  P: TClass;
begin
  Result := False;
  P := C;
  while P <> nil do
  begin
    if P = Sup then
      Exit(True);
    P := P.ClassParent;
  end;
end;

{ ---- ExitStack ---- }

constructor TExitStack.Create;
begin
  inherited Create;
  FEntries := nil;
end;

procedure TExitStack.PushEntry(const E: TExitEntry);
begin
  SetLength(FEntries, Length(FEntries) + 1);
  FEntries[High(FEntries)] := E;
end;

function TExitStack.Enter: Pointer;
begin
  Result := Self;
end;

function TExitStack.EnterContext(
  CM: TAbstractContextManager): Pointer;
var
  E: TExitEntry;
begin
  if CM = nil then
    raise EContextError.Create(
      '''builtins.NoneType'' object does not support the ' +
      'context manager protocol');
  Result := CM.Enter;
  E.Kind := ekManager;
  E.ExitFunc := nil;
  E.Callback := nil;
  E.Arg := nil;
  E.Manager := CM;
  PushEntry(E);
end;

function TExitStack.Push(
  CM: TAbstractContextManager): TAbstractContextManager;
var
  E: TExitEntry;
begin
  E.Kind := ekManager;
  E.ExitFunc := nil;
  E.Callback := nil;
  E.Arg := nil;
  E.Manager := CM;
  PushEntry(E);
  Result := CM;
end;

function TExitStack.Push(Func: TExitFunc): TExitFunc;
var
  E: TExitEntry;
begin
  E.Kind := ekExitFunc;
  E.ExitFunc := Func;
  E.Callback := nil;
  E.Arg := nil;
  E.Manager := nil;
  PushEntry(E);
  Result := Func;
end;

function TExitStack.Callback(Proc: TCallbackProc;
  Arg: Pointer): TCallbackProc;
var
  E: TExitEntry;
begin
  E.Kind := ekCallback;
  E.ExitFunc := nil;
  E.Callback := Proc;
  E.Arg := Arg;
  E.Manager := nil;
  PushEntry(E);
  Result := Proc;
end;

function TExitStack.PopAll: TExitStack;
begin
  Result := TExitStack.Create;
  Result.FEntries := FEntries;
  FEntries := nil;
end;

function TExitStack.Depth: Integer;
begin
  Result := Length(FEntries);
end;

procedure TExitStack.Close;
begin
  Exit(EmptyExcInfo);
end;

function TExitStack.Exit(const Exc: TContextExcInfo): Boolean;
var
  ReceivedExc: Boolean;
  SuppressedExc, PendingRaise: Boolean;
  CurInfo: TContextExcInfo;
  E: TExitEntry;
  PendingExc: Exception;
  Sup: Boolean;
begin
  ReceivedExc := Exc.HasExc;
  SuppressedExc := False;
  PendingRaise := False;
  PendingExc := nil;
  CurInfo := Exc;
  while Length(FEntries) > 0 do
  begin
    E := FEntries[High(FEntries)];
    SetLength(FEntries, Length(FEntries) - 1);
    Sup := False;
    try
      case E.Kind of
        ekExitFunc:
          Sup := E.ExitFunc(CurInfo);
        ekManager:
          Sup := E.Manager.Exit(CurInfo);
        ekCallback:
          E.Callback(E.Arg);
      end;
      if Sup then
      begin
        SuppressedExc := True;
        PendingRaise := False;
        PendingExc := nil;
        CurInfo := EmptyExcInfo;
      end;
    except
      on Ex: Exception do
      begin
        { FPC frees the caught instance at handler exit, so the
          pending exception is recreated from its class and
          message (custom exception fields are not preserved). }
        PendingRaise := True;
        PendingExc := TExceptionClass(Ex.ClassType).Create(Ex.Message);
        CurInfo := MakeExcInfo(PendingExc);
      end;
    end;
  end;
  if PendingRaise then
    raise PendingExc;
  Result := ReceivedExc and SuppressedExc;
end;

{ ---- closing ---- }

constructor TClosing.Create(Thing: TClosable);
begin
  inherited Create;
  FThing := Thing;
end;

function TClosing.Enter: Pointer;
begin
  Result := Pointer(FThing);
end;

function TClosing.Exit(const Exc: TContextExcInfo): Boolean;
begin
  FThing.Close;
  Result := False;
end;

{ ---- suppress ---- }

constructor TSuppress.Create(const Classes: array of TClass);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FClasses, Length(Classes));
  for I := 0 to High(Classes) do
    FClasses[I] := Classes[I];
end;

function TSuppress.Enter: Pointer;
begin
  Result := nil;
end;

function TSuppress.Exit(const Exc: TContextExcInfo): Boolean;
var
  I: Integer;
begin
  Result := False;
  if Exc.HasExc then
    for I := 0 to High(FClasses) do
      if IsSubclassOf(Exc.ExcClass, FClasses[I]) then
        Result := True;
end;

{ ---- nullcontext ---- }

constructor TNullContext.Create(EnterResult: Pointer);
begin
  inherited Create;
  FEnterResult := EnterResult;
end;

function TNullContext.Enter: Pointer;
begin
  Result := FEnterResult;
end;

function TNullContext.Exit(const Exc: TContextExcInfo): Boolean;
begin
  Result := False;
end;

{ ---- chdir ---- }

procedure ChdirOrRaise(const Path: string);
var
  Err: Integer;
begin
  if not SetCurrentDir(Path) then
  begin
    Err := GetLastOSError;
    raise EContextError.Create(Format('[Errno %d] %s: ''%s''',
      [Err, SysErrorMessage(Err), Path]));
  end;
end;

constructor TChdir.Create(const APath: string);
begin
  inherited Create;
  FPath := APath;
  FOldCwd := nil;
end;

function TChdir.Enter: Pointer;
begin
  SetLength(FOldCwd, Length(FOldCwd) + 1);
  FOldCwd[High(FOldCwd)] := GetCurrentDir;
  ChdirOrRaise(FPath);
  Result := nil;
end;

function TChdir.Exit(const Exc: TContextExcInfo): Boolean;
var
  Old: string;
begin
  Old := FOldCwd[High(FOldCwd)];
  SetLength(FOldCwd, Length(FOldCwd) - 1);
  ChdirOrRaise(Old);
  Result := False;
end;

{ ---- redirect_stdout, redirect_stderr ---- }

constructor TRedirectStream.Create(Stream: PStreamVariable;
  NewTarget: TObject);
begin
  inherited Create;
  FStream := Stream;
  FNewTarget := NewTarget;
end;

function TRedirectStream.Enter: Pointer;
begin
  SetLength(FOldTargets, Length(FOldTargets) + 1);
  FOldTargets[High(FOldTargets)] := FStream^;
  FStream^ := FNewTarget;
  Result := Pointer(FNewTarget);
end;

function TRedirectStream.Exit(const Exc: TContextExcInfo): Boolean;
begin
  FStream^ := FOldTargets[High(FOldTargets)];
  SetLength(FOldTargets, Length(FOldTargets) - 1);
  Result := False;
end;

{ ---- ContextDecorator ---- }

constructor TDecorated.Create(Manager: TAbstractContextManager;
  Func: TCallbackProc);
begin
  inherited Create;
  FManager := Manager;
  FFunc := Func;
end;

procedure TDecorated.Body(Arg, Entered: Pointer);
begin
  FFunc(Arg);
end;

procedure TDecorated.Call(Arg: Pointer);
begin
  RunContext(FManager, @Body, Arg);
end;

{ ---- with helper ---- }

procedure RunContext(CM: TAbstractContextManager;
  Body: TContextBodyProc; Arg: Pointer);
var
  Entered: Pointer;
  Info: TContextExcInfo;
  Suppressed: Boolean;
begin
  Entered := CM.Enter;
  Suppressed := False;
  try
    Body(Arg, Entered);
  except
    on E: Exception do
    begin
      Info := MakeExcInfo(E);
      if CM.Exit(Info) then
        Suppressed := True
      else
        raise;
    end;
  end;
  if not Suppressed then
    CM.Exit(EmptyExcInfo);
end;

end.
