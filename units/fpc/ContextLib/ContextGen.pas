unit ContextGen;

{ ContextGen - context managers written as a generator: Python's
  @contextlib.contextmanager.

  Translated from CPython 3.12 Lib/contextlib.py, class
  _GeneratorContextManager (see NOTICE.md; PSF-2.0, full license text in
  LICENSE-PSF.txt). The unit ContextLib has the other context managers.

    procedure TMyThing.Opened(Ctx: TGeneratorContext);
    begin
      OpenIt;                      // <setup>
      try
        Ctx.YieldValue(FHandle);   // the body of the with statement runs
      finally
        CloseIt;                   // <cleanup>
      end;
    end;

    Manager := TGeneratorContext.Create(@Opened);
    try
      ContextLib.RunContext(Manager, @Body, nil);
    finally
      Manager.Free;
    end;

  The procedure has a stack of its own (unit Fibers), so YieldValue may be
  called at any depth. An exception of the body is raised by YieldValue, and
  the procedure may handle it, which suppresses it, or raise another one.

  Adaptations:
  - The generator is a method or a procedure, also a nested one. Its
    argument is Ctx.Arg.
  - YieldValue raises a copy of the exception of the body, because both the
    generator and the caller free what they handle. When the generator lets
    this copy pass, Exit returns False, and the caller goes on with the
    original.
  - A generator that ends takes the place of StopIteration, which is no
    exception here; the special cases for a StopIteration that the body
    raises do not arise.
  - A generator that is closed while it waits gets EContextGeneratorExit. It
    is a descendant of Exception like all others: "on E: Exception" catches
    it, so a generator that does this has to raise it again. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}

interface

uses
  SysUtils, ContextLib, Fibers, PyErrors;

type
  { GeneratorExit }
  EContextGeneratorExit = class(EPyError)
    function PyName: string; override;
  end;

  TGeneratorContext = class;
  TContextGenerator = procedure(Ctx: TGeneratorContext) of object;
  TContextNestedGenerator = procedure(Ctx: TGeneratorContext) is nested;

  TGeneratorContext = class(TAbstractContextManager)
  private
    FMethod: TContextGenerator;
    FNested: TContextNestedGenerator;
    FArg: Pointer;
    FFiber: TFiber;
    FUsed, FEnded, FHasError: Boolean;
    FValue: Pointer;
    { what the next step raises in the generator }
    FThrown: Exception;
    { how to know it again: its address and that of its text, which cannot be
      used for another one while it is held here }
    FThrownAddress: Pointer;
    FThrownText: string;
    { what left the generator }
    FError: Exception;
    FErrorIsThrown: Boolean;
    procedure Body;
    procedure CheckError;
    function Step(Thrown: Exception): Boolean;
    procedure CloseAfter(const Message: string);
  public
    constructor Create(Generator: TContextGenerator; Arg: Pointer = nil);
      overload;
    constructor Create(Generator: TContextNestedGenerator;
      Arg: Pointer = nil); overload;
    destructor Destroy; override;
    { for the generator: gives Value to the with statement, and returns when
      its body has ended }
    procedure YieldValue(Value: Pointer = nil);
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
    { a new object with the same generator and argument }
    function RecreateCm: TAbstractContextManager; override;
    { generator.close() }
    procedure Close;
    property Arg: Pointer read FArg;
  end;

implementation

function EContextGeneratorExit.PyName: string;
begin
  Result := 'GeneratorExit';
end;

constructor TGeneratorContext.Create(Generator: TContextGenerator;
  Arg: Pointer);
begin
  inherited Create;
  FMethod := Generator;
  FArg := Arg;
end;

constructor TGeneratorContext.Create(Generator: TContextNestedGenerator;
  Arg: Pointer);
begin
  inherited Create;
  FNested := Generator;
  FArg := Arg;
end;

destructor TGeneratorContext.Destroy;
begin
  { what is left of the generator runs now; its errors have nowhere to go }
  try
    if FFiber <> nil then
      Close;
  except
  end;
  FError.Free;
  FFiber.Free;
  inherited Destroy;
end;

{ runs on the stack of the fiber }
procedure TGeneratorContext.Body;
begin
  try
    if Assigned(FMethod) then
      FMethod(Self)
    else
      FNested(Self);
  except
    { the exception must live longer than this handler }
    if ExceptObject is Exception then
      FError := Exception(AcquireExceptionObject)
    else
      FError := Exception.Create(ExceptObject.ClassName);
    FHasError := True;
    { the one that YieldValue raised, and not one that took its place in
      memory }
    FErrorIsThrown := (Pointer(FError) = FThrownAddress) and
      (Pointer(FError.Message) = Pointer(FThrownText));
  end;
  FEnded := True;
end;

procedure TGeneratorContext.YieldValue(Value: Pointer);
var
  E: Exception;
begin
  if (FFiber = nil) or (TFiber.Current <> FFiber) then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('yield outside of the generator');
  FValue := Value;
  FFiber.Pause;
  E := FThrown;
  FThrown := nil;
  if E <> nil then
    raise E;
end;

{ raise what left the generator }
procedure TGeneratorContext.CheckError;
var
  E: Exception;
begin
  if not FHasError then
    System.Exit;
  E := FError;
  FError := nil;
  FHasError := False;
  raise E;
end;

{ next(gen), or gen.throw(Thrown), which takes the exception over: True when
  the generator yields, False when it ends (StopIteration) or raises }
function TGeneratorContext.Step(Thrown: Exception): Boolean;
begin
  if FEnded then
  begin
    { an ended generator raises what is thrown into it }
    FError := Thrown;
    FHasError := Thrown <> nil;
    FErrorIsThrown := FHasError;
    System.Exit(False);
  end;
  if FFiber = nil then
    FFiber := TFiber.Create(@Body);
  FThrown := Thrown;
  FThrownAddress := Pointer(Thrown);
  FThrownText := '';
  FErrorIsThrown := False;
  if Thrown <> nil then
  begin
    { a text of its own }
    FThrownText := Copy(Thrown.Message, 1, MaxInt);
    Thrown.Message := FThrownText;
  end;
  FFiber.Resume;
  Result := not FEnded;
end;

function TGeneratorContext.Enter: Pointer;
begin
  { these objects work once, for one with statement }
  if FUsed then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create(
      '''_GeneratorContextManager'' object has no attribute ''args''');
  FUsed := True;
  if Step(nil) then
    System.Exit(FValue);
  CheckError;
  { DOWNPORT: raise -> error code }
  raise EPyRuntimeError.Create('generator didn''t yield');
end;

procedure TGeneratorContext.CloseAfter(const Message: string);
begin
  { Python raises the error first and closes the generator in the finally
    part, where another error takes the place of the first. The other order
    does the same without an exception that is replaced, which Free Pascal
    would not free. }
  Close;
  { DOWNPORT: raise -> error code }
  raise EPyRuntimeError.Create(Message);
end;

function TGeneratorContext.Exit(const Exc: TContextExcInfo): Boolean;
begin
  Result := False;
  if not Exc.HasExc then
  begin
    if Step(nil) then
      CloseAfter('generator didn''t stop');
    CheckError;
    System.Exit;
  end;
  if Exc.ExcObj <> nil then
    Result := Step(PyErrors.CopyException(Exc.ExcObj))
  else
    { Need to force instantiation }
    Result := Step(ExceptClass(Exc.ExcClass).Create(Exc.ExcMessage));
  if Result then
    CloseAfter('generator didn''t stop after throw()');
  { it ended without an exception, so it has dealt with the one from the
    body }
  if not FHasError then
    System.Exit(True);
  { only re-raise if it's *not* the exception that was passed to throw(),
    because Exit must not raise an exception unless Exit itself failed }
  if FErrorIsThrown then
  begin
    FreeAndNil(FError);
    FHasError := False;
    System.Exit(False);
  end;
  CheckError;
end;

function TGeneratorContext.RecreateCm: TAbstractContextManager;
begin
  if Assigned(FMethod) then
    Result := TGeneratorContext.Create(FMethod, FArg)
  else
    Result := TGeneratorContext.Create(FNested, FArg);
end;

procedure TGeneratorContext.Close;
begin
  { one that has not started has nothing to clean up }
  if (FFiber = nil) or FEnded then
  begin
    FEnded := True;
    System.Exit;
  end;
  if Step(EContextGeneratorExit.Create('')) then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('generator ignored GeneratorExit');
  if FHasError and (FErrorIsThrown or
      (FError is EContextGeneratorExit)) then
  begin
    FreeAndNil(FError);
    FHasError := False;
  end;
  CheckError;
end;

end.
