unit Fibers;

{ Fibers - procedures with a stack of their own, which stop in the middle and
  go on later (own infrastructure of the Asyncio unit; it takes the place of
  Python's coroutine frames).

  - Resume runs the procedure of a fiber until it calls Pause or ends, and
    then returns. A fiber may resume other fibers.
  - Exceptions work as usual inside a fiber, also when it pauses in an except
    or finally block. An exception must not leave the procedure: it would have
    nowhere to go, and ends the program.
  - A fiber stays in the thread that resumed it first.
  - Unix: getcontext, makecontext and swapcontext of the C library, on x86-64,
    i386, AArch64 and other 64-bit processors. Windows: the fibers of the
    system.
  - The stack has a fixed size, DefaultFiberStack if none is given; memory is
    used as the stack grows. On Unix a page without access is below it, so an
    overflow is a segmentation fault and not damage somewhere else. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

type
  EFiberError = class(Exception);
  TFiberProc = procedure of object;

  TFiber = class
  private
    FProc: TFiberProc;
    FStackSize: PtrUInt;
    FStack: Pointer;
    FContext: Pointer;
    FCaller: TFiber;        { who resumed it; nil for the thread itself }
    FStarted, FRunning, FFinished: Boolean;
    FAddrList: Pointer;
    FObjList: Pointer;
    procedure Prepare;
    procedure Release;
    procedure SwitchFrom(Other: TFiber);
    procedure Execute;
  public
    constructor Create(AProc: TFiberProc; AStackSize: PtrUInt = 0);
    { the procedure must have ended, or never have started: what it holds is
      lost otherwise }
    destructor Destroy; override;
    procedure Resume;
    { from inside the fiber }
    procedure Pause;
    { the fiber that is running in this thread, or nil }
    class function Current: TFiber;
    property Started: Boolean read FStarted;
    property Running: Boolean read FRunning;
    property Finished: Boolean read FFinished;
  end;

var
  DefaultFiberStack: PtrUInt = 256 * 1024;

implementation

{$IFDEF UNIX}
uses
  BaseUnix;

const
  { more than ucontext_t takes on any processor }
  ContextBytes = 8192;
  PageBytes = 65536;         { as large as any page }

type
  { the beginning of ucontext_t, the same on all processors }
  PContextHead = ^TContextHead;
  TContextHead = record
    Flags: PtrUInt;
    Link: Pointer;
    StackAddress: Pointer;
    StackFlags: LongInt;
    StackBytes: PtrUInt;
  end;
  TContextProc = procedure; cdecl;

function c_getcontext(Context: Pointer): LongInt; cdecl;
  { fills a context with the state of the thread as it is now }
  external 'c' name 'getcontext';
procedure c_makecontext(Context: Pointer; Proc: TContextProc; Args: LongInt);
  cdecl; varargs; external 'c' name 'makecontext';
{ changes a context so that it starts Proc on a stack of its own }
function c_swapcontext(Save, Next: Pointer): LongInt; cdecl;
  external 'c' name 'swapcontext';
{ saves the state in Save and goes on with Next }
{$ENDIF}

{$IFDEF WINDOWS}
type
  TWinFiberProc = procedure(Data: Pointer); stdcall;

function CreateFiberEx(Commit, Reserve: PtrUInt; Flags: LongWord;
  Proc: TWinFiberProc; Data: Pointer): Pointer; stdcall;
  { Windows has fibers of its own, so only these four calls are needed }
  external 'kernel32' name 'CreateFiberEx';
procedure DeleteFiber(Context: Pointer); stdcall;
  external 'kernel32' name 'DeleteFiber';
procedure SwitchToFiber(Context: Pointer); stdcall;
  external 'kernel32' name 'SwitchToFiber';
function ConvertThreadToFiberEx(Data: Pointer; Flags: LongWord): Pointer;
  stdcall; external 'kernel32' name 'ConvertThreadToFiberEx';
{$ENDIF}

threadvar
  CurrentFiber: TFiber;
  ThreadFiber: TFiber;       { stands for the thread's own stack }

{ ---- the run-time library's lists of handlers and exceptions ----

  They are per thread and not reachable directly. The list of handlers is
  read and changed by adding one and taking it off again, that of exceptions
  through RaiseList and an exception that is handled at once. }

{$IFNDEF WIN64}
function PushExceptAddr(Kind: LongInt; Buf, Item: Pointer): PJmp_buf;
  external name 'FPC_PUSHEXCEPTADDR';
procedure PopAddrStack; external name 'FPC_POPADDRSTACK';
{$ENDIF}

function SwapAddrList(NewList: Pointer): Pointer;
{$IFDEF WIN64}
begin
  { exceptions of the system, which are found on the stack }
  Result := NewList;
end;
{$ELSE}
var
  Item: TExceptAddr;
  Buf: Jmp_buf;
begin
  { the item goes to the front of the list, so its Next is the old front }
  PushExceptAddr(1, @Buf, @Item);
  Result := Item.Next;
  { taking it off again makes Next the front }
  Item.Next := NewList;
  PopAddrStack;
end;
{$ENDIF}

type
  ESwap = class(Exception);

procedure SetObjList(NewList: Pointer);
begin
  { nothing to change; an exception costs time }
  if RaiseList = NewList then
    Exit;
  try
    { during the handler the list starts with this exception, and the end of
      the handler takes it off }
    raise ESwap.Create('');
  except
    RaiseList^.Next := NewList;
  end;
end;

{ ---- stacks ---- }

{$IFDEF UNIX}
var
  { stacks of the default size that are free }
  Free_: array[0..63] of Pointer;
  FreeCount: Integer = 0;
  FreeLock: TRTLCriticalSection;

function NewStack(Size: PtrUInt): Pointer;
begin
  Result := nil;
  { only stacks of the usual size are kept for later }
  if Size = DefaultFiberStack then
  begin
    EnterCriticalSection(FreeLock);
    if FreeCount > 0 then
    begin
      Dec(FreeCount);
      Result := Free_[FreeCount];
    end;
    LeaveCriticalSection(FreeLock);
    if Result <> nil then
      Exit;
  end;
  { a page more than asked for: the lowest one stays without rights, so a
    stack that grows too far stops the program and does not spoil other memory
    }
  Result := FpMMap(nil, Size + PageBytes, PROT_READ or PROT_WRITE,
    MAP_PRIVATE or MAP_ANONYMOUS, -1, 0);
  if Result = MAP_FAILED then
    raise EOutOfMemory.Create('no memory for the stack of a fiber');
  FpMProtect(Result, PageBytes, PROT_NONE);
end;

procedure FreeStack(Stack: Pointer; Size: PtrUInt);
begin
  { keep the stack, if there is still room for it }
  if Size = DefaultFiberStack then
  begin
    EnterCriticalSection(FreeLock);
    if FreeCount <= High(Free_) then
    begin
      Free_[FreeCount] := Stack;
      Inc(FreeCount);
      Stack := nil;
    end;
    LeaveCriticalSection(FreeLock);
  end;
  { the wrong size, or enough of them already }
  if Stack <> nil then
    FpMUnMap(Stack, Size + PageBytes);
end;
{$ENDIF}

{ ---- TFiber ---- }

{ the first procedure on the stack of a fiber }
{$IFDEF UNIX}
procedure FiberMain; cdecl;
{$ELSE}
procedure FiberMain(Data: Pointer); stdcall;
{$ENDIF}
begin
  CurrentFiber.Execute;
  { not reached }
  Halt(217);
end;

constructor TFiber.Create(AProc: TFiberProc; AStackSize: PtrUInt);
begin
  inherited Create;
  FProc := AProc;
  FStackSize := AStackSize;
  if FStackSize = 0 then
    FStackSize := DefaultFiberStack;
  { round up to whole pages of 64 KB }
  FStackSize := (FStackSize + 65535) and not PtrUInt(65535);
end;

destructor TFiber.Destroy;
begin
  Release;
  inherited Destroy;
end;

{ makes the stack and the context }
procedure TFiber.Prepare;
{$IFDEF UNIX}
var
  Head: PContextHead;
begin
  FStack := NewStack(FStackSize);
  { makecontext works on a context that getcontext has filled }
  FContext := GetMem(ContextBytes);
  FillChar(FContext^, ContextBytes, 0);
  c_getcontext(FContext);
  Head := FContext;
  Head^.Link := nil;
  { the guard page lies below the stack }
  Head^.StackAddress := FStack + PageBytes;
  Head^.StackFlags := 0;
  Head^.StackBytes := FStackSize;
  { no frame above that of FiberMain }
  {$IFDEF CPUX86_64}
  { the saved frame pointer, so that a walk along the frames ends here }
  PPointer(FContext + 120)^ := nil;
  {$ENDIF}
  {$IFDEF CPUAARCH64}
  { the same for the frame register of ARM }
  PPointer(FContext + 416)^ := nil;
  {$ENDIF}
  c_makecontext(FContext, @FiberMain, 0);
end;
{$ELSE}
begin
  { 64 KB are made ready at once and the rest when it is used }
  FContext := CreateFiberEx(65536, FStackSize, 1 { with the FPU },
    @FiberMain, nil);
  if FContext = nil then
    raise EOutOfMemory.Create('no memory for the stack of a fiber');
end;
{$ENDIF}

procedure TFiber.Release;
begin
  { a thread's own fiber has a context but no stack of its own }
  {$IFDEF UNIX}
  if FStack <> nil then
    FreeStack(FStack, FStackSize);
  FStack := nil;
  if FContext <> nil then
    FreeMem(FContext);
  {$ELSE}
  if FContext <> nil then
    DeleteFiber(FContext);
  {$ENDIF}
  FContext := nil;
end;

{ goes on with Self; returns when somebody goes on with Other }
procedure TFiber.SwitchFrom(Other: TFiber);
begin
  { the new fiber starts with its own lists; those of Other are kept in the
    object }
  Other.FAddrList := SwapAddrList(nil);
  Other.FObjList := RaiseList;
  {$IFDEF UNIX}
  { this call returns much later, when somebody switches back to Other }
  c_swapcontext(Other.FContext, FContext);
  {$ELSE}
  SwitchToFiber(FContext);
  {$ENDIF}
  { here Other runs again, so its lists are put back }
  SetObjList(Other.FObjList);
  SwapAddrList(Other.FAddrList);
end;

procedure TFiber.Execute;
begin
  { a new stack has no exceptions that are being handled }
  SetObjList(nil);
  { the work of the fiber; it may pause and go on many times }
  FProc();
  FFinished := True;
  { back to the caller for the last time, because there is nothing to return
    to }
  Pause;
end;

function OwnFiber: TFiber;
begin
  Result := ThreadFiber;
  if Result <> nil then
    Exit;
  Result := TFiber.Create(nil);
  {$IFDEF UNIX}
  { a place to save the thread's own state; the first switch fills it }
  Result.FContext := GetMem(ContextBytes);
  FillChar(Result.FContext^, ContextBytes, 0);
  {$ELSE}
  Result.FContext := ConvertThreadToFiberEx(nil, 1);
  {$ENDIF}
  ThreadFiber := Result;
end;

procedure TFiber.Resume;
var
  From: TFiber;
begin
  if FFinished then
    raise EFiberError.Create('the fiber has ended');
  if FRunning then
    raise EFiberError.Create('the fiber is running');
  { the fiber that calls, or nil when the thread itself does }
  From := CurrentFiber;
  FCaller := From;
  if From = nil then
    FCaller := OwnFiber;
  { the stack is only made when the fiber is first used }
  if not FStarted then
  begin
    Prepare;
    FStarted := True;
  end;
  FRunning := True;
  CurrentFiber := Self;
  { returns when the fiber pauses or ends }
  SwitchFrom(FCaller);
  CurrentFiber := From;
  { the stack is free again as soon as the work is done }
  if FFinished then
    Release;
end;

procedure TFiber.Pause;
begin
  { Self is saved and the caller goes on inside its Resume }
  FRunning := False;
  FCaller.SwitchFrom(Self);
end;

class function TFiber.Current: TFiber;
begin
  Result := CurrentFiber;
end;

{ the fiber that stands for a thread goes with the thread }
procedure DropThreadFiber;
begin
  {$IFDEF WINDOWS}
  { Windows frees the fiber of a thread itself }
  if ThreadFiber <> nil then
    ThreadFiber.FContext := nil;
  {$ENDIF}
  FreeAndNil(ThreadFiber);
end;

{$IFDEF UNIX}
procedure FreeStacks;
begin
  { the stacks that were kept for later }
  while FreeCount > 0 do
  begin
    Dec(FreeCount);
    FpMUnMap(Free_[FreeCount], DefaultFiberStack + PageBytes);
  end;
  DoneCriticalSection(FreeLock);
end;

initialization
  InitCriticalSection(FreeLock);
{$ELSE}
initialization
{$ENDIF}

finalization
  DropThreadFiber;
  {$IFDEF UNIX}
  FreeStacks;
  {$ENDIF}
end.
