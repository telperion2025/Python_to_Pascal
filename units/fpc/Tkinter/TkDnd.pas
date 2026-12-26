unit TkDnd;

{ TkDnd - Free Pascal port of Python's tkinter.dnd: drag and drop within one
  program.

  Translated from CPython 3.12, Lib/tkinter/dnd.py. The long text at the top
  of that file explains the protocol; in short:
  - A handler of <ButtonPress> calls DndStart(Source, Event).
  - While the pointer moves, the widget under it, then its master and so on,
    is asked for a target by its accept function.
  - The target is told by DndEnter, DndMotion and DndLeave, and by DndCommit
    when the button is released over it. Last the source gets DndEnd.

  Adaptations:
  - Sources and targets are classes to derive from. Python takes any object
    with these methods.
  - Python looks for the attribute dnd_accept of a widget; here SetDndAccept
    gives a widget such a function.
  - The handler frees itself after DndEnd. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Tkinter;

type
  TDndSource = class;

  TDndTarget = class
  public
    procedure DndEnter(Source: TDndSource;
      Event: TTkEvent); virtual; abstract;
    procedure DndMotion(Source: TDndSource;
      Event: TTkEvent); virtual; abstract;
    procedure DndLeave(Source: TDndSource;
      Event: TTkEvent); virtual; abstract;
    procedure DndCommit(Source: TDndSource;
      Event: TTkEvent); virtual; abstract;
  end;

  TDndSource = class
  public
    { Target is nil if there was none, also after a cancel over none }
    procedure DndEnd(Target: TDndTarget;
      Event: TTkEvent); virtual; abstract;
  end;

  { the target that takes the source, or nil }
  TDndAccept = function(Source: TDndSource;
    Event: TTkEvent): TDndTarget of object;

  { tkinter.dnd.DndHandler }
  TDndHandler = class(TTkObject)
  private
    FRoot: TTk;
    FSource: TDndSource;
    FTarget: TDndTarget;
    FInitialWidget: TMisc;
    FReleasePattern: string;
    FSaveCursor: string;
    procedure OnMotion(Event: TTkEvent);
    procedure OnRelease(Event: TTkEvent);
    procedure Finish(Event: TTkEvent; Commit: Boolean);
  public
    constructor Create(ASource: TDndSource; Event: TTkEvent);
    destructor Destroy; override;
    function TclName: string; override;
    { ends the drag; the handler is freed }
    procedure Cancel(Event: TTkEvent = nil);
    property Source: TDndSource read FSource;
    property Target: TDndTarget read FTarget;
    property InitialWidget: TMisc read FInitialWidget;
  end;

{ nil if there is a drag already, or the button is above 5 }
function DndStart(Source: TDndSource; Event: TTkEvent): TDndHandler;
{ widget.dnd_accept = Accept; nil takes it away }
procedure SetDndAccept(Widget: TMisc; Accept: TDndAccept);

implementation

uses
  Classes, SysUtils;

type
  { the accept function of a widget, which frees it }
  TAcceptor = class(TTkObject)
  public
    Widget: TMisc;
    Accept: TDndAccept;
    constructor Create(AWidget: TMisc; AnAccept: TDndAccept);
    destructor Destroy; override;
    function TclName: string; override;
  end;

var
  Acceptors: TFPList = nil;
  { root.__dnd }
  Handlers: TFPList = nil;

{ the widget is the owner and frees it }
constructor TAcceptor.Create(AWidget: TMisc; AnAccept: TDndAccept);
begin
  inherited Create;
  Widget := AWidget;
  Accept := AnAccept;
  Acceptors.Add(Self);
  SetOwner(AWidget);
end;

destructor TAcceptor.Destroy;
begin
  Acceptors.Remove(Self);
  inherited Destroy;
end;

function TAcceptor.TclName: string;
begin
  Result := Widget.TclName;
end;

{ nil if the widget takes nothing }
function FindAcceptor(Widget: TMisc): TAcceptor;
var
  N: Integer;
begin
  for N := 0 to Acceptors.Count - 1 do
    if TAcceptor(Acceptors[N]).Widget = Widget then
      Exit(TAcceptor(Acceptors[N]));
  Result := nil;
end;

procedure SetDndAccept(Widget: TMisc; Accept: TDndAccept);
begin
  { at most one function for each widget }
  FindAcceptor(Widget).Free;
  if Accept <> nil then
    TAcceptor.Create(Widget, Accept);
end;

{ starts dragging Source with the mouse button of the event }
function DndStart(Source: TDndSource; Event: TTkEvent): TDndHandler;
var
  N: Integer;
begin
  if (Event.Num > 5) or (Event.Widget = nil) then
    Exit(nil);
  { Don't start recursive dnd }
  for N := 0 to Handlers.Count - 1 do
    if TDndHandler(Handlers[N]).FRoot = Event.Widget.Root then
      Exit(nil);
  Result := TDndHandler.Create(Source, Event);
end;

constructor TDndHandler.Create(ASource: TDndSource; Event: TTkEvent);
var
  Button: string;
begin
  inherited Create;
  { the root is the owner, and only one handler may run in it }
  FRoot := Event.Widget.Root;
  Handlers.Add(Self);
  SetOwner(FRoot);
  FSource := ASource;
  FInitialWidget := Event.Widget;
  Button := IntToStr(Event.Num);
  FReleasePattern := '<B' + Button + '-ButtonRelease-' + Button + '>';
  { to restore it at the end }
  FSaveCursor := FInitialWidget['cursor'].AsStr;
  { follow the mouse until the button is released }
  FInitialWidget.Bind(FReleasePattern, @OnRelease);
  FInitialWidget.Bind('<Motion>', @OnMotion);
  FInitialWidget['cursor'] := 'hand2';
end;

destructor TDndHandler.Destroy;
begin
  Handlers.Remove(Self);
  inherited Destroy;
end;

function TDndHandler.TclName: string;
begin
  Result := '';
end;

procedure TDndHandler.OnMotion(Event: TTkEvent);
var
  W: TMisc;
  NewTarget, OldTarget: TDndTarget;
  A: TAcceptor;
begin
  { the widget under the mouse, or the nearest one above it that accepts }
  W := FInitialWidget.WinfoContaining(Event.XRoot, Event.YRoot);
  NewTarget := nil;
  while W <> nil do
  begin
    A := FindAcceptor(W);
    if A <> nil then
    begin
      NewTarget := A.Accept(FSource, Event);
      if NewTarget <> nil then
        Break;
    end;
    W := W.Master;
  end;
  OldTarget := FTarget;
  { still over the same target }
  if OldTarget = NewTarget then
  begin
    if OldTarget <> nil then
      OldTarget.DndMotion(FSource, Event);
  end
  else
  begin
    { leave the old target before the new one is entered }
    if OldTarget <> nil then
    begin
      FTarget := nil;
      OldTarget.DndLeave(FSource, Event);
    end;
    if NewTarget <> nil then
    begin
      NewTarget.DndEnter(FSource, Event);
      FTarget := NewTarget;
    end;
  end;
end;

{ dropped on the target }
procedure TDndHandler.OnRelease(Event: TTkEvent);
begin
  Finish(Event, True);
end;

{ given up by the program }
procedure TDndHandler.Cancel(Event: TTkEvent);
begin
  Finish(Event, False);
end;

procedure TDndHandler.Finish(Event: TTkEvent; Commit: Boolean);
var
  ATarget: TDndTarget;
  ASource: TDndSource;
begin
  { the fields are cleared before the callbacks run }
  ATarget := FTarget;
  ASource := FSource;
  try
    Handlers.Remove(Self);
    FInitialWidget.Unbind(FReleasePattern);
    FInitialWidget.Unbind('<Motion>');
    FInitialWidget['cursor'] := FSaveCursor;
    FTarget := nil;
    FSource := nil;
    FInitialWidget := nil;
    { nil: released where nothing accepts it }
    if ATarget <> nil then
    begin
      if Commit then
        ATarget.DndCommit(ASource, Event)
      else
        ATarget.DndLeave(ASource, Event);
    end;
  finally
    try
      { the source is told in any case }
      ASource.DndEnd(ATarget, Event);
    finally
      Free;
    end;
  end;
end;

initialization
  Acceptors := TFPList.Create;
  Handlers := TFPList.Create;

finalization
  Acceptors.Free;
  Handlers.Free;
end.
