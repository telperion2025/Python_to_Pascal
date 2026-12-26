unit TkSimpleDialog;

{ TkSimpleDialog - Free Pascal port of Python's tkinter.simpledialog: a
  base for dialogs of one's own, and questions for a number or a text.

  Translated from CPython 3.12, Lib/tkinter/simpledialog.py.

    Age := AskInteger('Form', 'Your age', ['minvalue', 0, 'parent', Root]);
    if not Age.IsNone then ...

  Adaptations:
  - The attribute result of Dialog is Value, and the methods ok and cancel
    take no event. Python's _QueryDialog and its kin are not in the
    interface, as there.
  - Dialog's constructor waits until the user closes the dialog, as in
    Python, and calls Body, ButtonBox, Validate and Apply, so a derived
    class must set its fields before it calls inherited Create.
  - Without a parent Python makes a hidden root and destroys it with the
    dialog. Here freeing the dialog frees that root.
  - Buttons are counted from 0; -1 stands for None in SimpleDialog. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Tkinter;

type
  { tkinter.simpledialog.SimpleDialog: a text and buttons. It belongs to
    its window and is freed with it. }
  TSimpleDialog = class(TTkObject)
  private
    FRoot: TToplevel;
    FFrame: TFrame;
    FMessage: TMessage;
    FNum, FCancel, FDefault: Integer;
    procedure ButtonPressed(const Args: array of TTkValue);
  protected
    procedure ReturnEvent(Event: TTkEvent); virtual;
    procedure WmDeleteWindow; virtual;
  public
    constructor Create(AMaster: TMisc; const Text: string;
      const Buttons: array of string; ADefault: Integer = -1;
      ACancel: Integer = -1; const Title: string = '';
      const AClassName: string = '');
    destructor Destroy; override;
    function TclName: string; override;
    { shows the dialog; the result is the number of the button }
    function Go: Integer;
    procedure Done(ANum: Integer);
    property Root: TToplevel read FRoot;
    property Frame: TFrame read FFrame;
    property Message: TMessage read FMessage;
    property Num: Integer read FNum;
  end;

  { tkinter.simpledialog.Dialog }
  TDialog = class(TToplevel)
  private
    FParent: TMisc;
    FTempRoot: TTk;
    FInitialFocus: TMisc;
  protected
    { makes the body; the result is the widget that has the focus first, or
      nil }
    function Body(AMaster: TFrame): TMisc; virtual;
    { makes the buttons OK and Cancel }
    procedure ButtonBox; virtual;
    { False keeps the dialog open }
    function Validate: Boolean; virtual;
    { processes the data, before the window is destroyed }
    procedure Apply; virtual;
  public
    { result: TkNone if the user cancels }
    Value: TTkValue;
    { AParent nil: no parent }
    constructor Create(AParent: TMisc; const ATitle: string = '');
    destructor Destroy; override;
    procedure DestroyWidget; override;
    procedure Ok;
    procedure Cancel;
    property Parent: TMisc read FParent;
    property InitialFocus: TMisc read FInitialFocus write FInitialFocus;
  end;

{ These return TkNone if the user cancels. Pairs: initialvalue, minvalue,
  maxvalue, parent; for a text also show ('*' for a password). }
function AskInteger(const Title, Prompt: string;
  const Pairs: array of TTkValue): TTkValue;
function AskInteger(const Title, Prompt: string): TTkValue;
function AskFloat(const Title, Prompt: string;
  const Pairs: array of TTkValue): TTkValue;
function AskFloat(const Title, Prompt: string): TTkValue;
function AskString(const Title, Prompt: string;
  const Pairs: array of TTkValue): TTkValue;
function AskString(const Title, Prompt: string): TTkValue;

{ _place_window and _setup_dialog }
procedure PlaceDialogWindow(W: TToplevel; Parent: TMisc = nil);
procedure SetupDialogWindow(W: TToplevel);

implementation

uses
  SysUtils, Math, PyErrors, TkMessageBox;

type
  TQueryKind = (qkInteger, qkFloat, qkString);

  { _QueryDialog, and _QueryInteger, _QueryFloat and _QueryString }
  TQueryDialog = class(TDialog)
  private
    FKind: TQueryKind;
    FPrompt: string;
    FInitialValue, FMinValue, FMaxValue, FShow: TTkValue;
    FEntry: TEntry;
    function GetResult: TTkValue;
  protected
    function Body(AMaster: TFrame): TMisc; override;
    function Validate: Boolean; override;
  public
    constructor Create(AKind: TQueryKind; const ATitle, APrompt: string;
      const Pairs: array of TTkValue);
    procedure DestroyWidget; override;
  end;

{ ---- SimpleDialog ---- }

constructor TSimpleDialog.Create(AMaster: TMisc; const Text: string;
  const Buttons: array of string; ADefault, ACancel: Integer;
  const Title, AClassName: string);
var
  N: Integer;
  B: TButton;
begin
  inherited Create;
  if AClassName <> '' then
    FRoot := TToplevel.Create(AMaster, ['class_', AClassName])
  else
    FRoot := TToplevel.Create(AMaster);
  { the window is the owner of the dialog object }
  SetOwner(FRoot);
  if Title <> '' then
  begin
    FRoot.Title(Title);
    FRoot.IconName(Title);
  end;
  SetupDialogWindow(FRoot);
  { the text, with a width that fits it }
  FMessage := TMessage.Create(FRoot, ['text', Text, 'aspect', 400]);
  FMessage.Pack(['expand', 1, 'fill', 'both']);
  FFrame := TFrame.Create(FRoot);
  FFrame.Pack;
  { closing the window in some other way gives the default }
  FNum := ADefault;
  FCancel := ACancel;
  FDefault := ADefault;
  FRoot.Bind('<Return>', @ReturnEvent);
  for N := 0 to High(Buttons) do
  begin
    { each button knows its number }
    B := TButton.Create(FFrame, ['text', Buttons[N], 'command',
      TkPartial(@ButtonPressed, [N])]);
    if N = ADefault then
      { a border shows which one the Return key takes }
      B.Config(['relief', 'ridge', 'borderwidth', 8]);
    B.Pack(['side', 'left', 'fill', 'both', 'expand', 1]);
  end;
  FRoot.Protocol('WM_DELETE_WINDOW', @WmDeleteWindow);
  FRoot.Transient(AMaster);
  PlaceDialogWindow(FRoot, AMaster);
end;

destructor TSimpleDialog.Destroy;
begin
  if (FRoot <> nil) and FRoot.Alive then
    FRoot.DestroyWidget;
  inherited Destroy;
end;

function TSimpleDialog.TclName: string;
begin
  Result := FRoot.TclName;
end;

function TSimpleDialog.Go: Integer;
begin
  { only a visible window can take the grab }
  FRoot.WaitVisibility;
  FRoot.GrabSet;
  { the loop runs until Done is called }
  FRoot.MainLoop;
  FRoot.DestroyWidget;
  Result := FNum;
end;

procedure TSimpleDialog.ReturnEvent(Event: TTkEvent);
begin
  { no default: Return is not allowed }
  if FDefault < 0 then
    FRoot.Bell
  else
    Done(FDefault);
end;

procedure TSimpleDialog.WmDeleteWindow;
begin
  { no button for Cancel: the window cannot be closed }
  if FCancel < 0 then
    FRoot.Bell
  else
    Done(FCancel);
end;

procedure TSimpleDialog.ButtonPressed(const Args: array of TTkValue);
begin
  Done(Args[0].AsInt);
end;

procedure TSimpleDialog.Done(ANum: Integer);
begin
  FNum := ANum;
  FRoot.Quit;
end;

{ ---- Dialog ---- }

constructor TDialog.Create(AParent: TMisc; const ATitle: string);
var
  AMaster: TMisc;
  BodyFrame: TFrame;
begin
  AMaster := AParent;
  if AMaster = nil then
  { without a parent, a hidden root is made for the dialog }
  begin
    AMaster := GetTempRoot;
    if TTk(AMaster).Temporary then
      FTempRoot := TTk(AMaster);
  end;
  inherited Create(AMaster);
  { remain invisible for now }
  Withdraw;
  { If the parent is not viewable, don't make the child transient, or else
    it would be opened withdrawn }
  if (AParent <> nil) and AParent.WinfoViewable then
    Transient(AParent);
  if ATitle <> '' then
    Title(ATitle);
  SetupDialogWindow(Self);
  { no answer yet }
  FParent := AParent;
  Value := TkNone;
  BodyFrame := TFrame.Create(Self);
  { descendants put their widgets into the body }
  FInitialFocus := Body(BodyFrame);
  BodyFrame.Pack(['padx', 5, 'pady', 5]);
  ButtonBox;
  if FInitialFocus = nil then
    FInitialFocus := Self;
  Protocol('WM_DELETE_WINDOW', @Cancel);
  PlaceDialogWindow(Self, AParent);
  FInitialFocus.FocusSet;
  { wait for window to appear on screen before calling grab_set }
  WaitVisibility;
  GrabSet;
  { this returns when the dialog has been closed }
  WaitWindow(Self);
end;

destructor TDialog.Destroy;
var
  Temp: TTk;
begin
  { the root must go after this window, which is its child }
  Temp := FTempRoot;
  FTempRoot := nil;
  inherited Destroy;
  Temp.Free;
end;

procedure TDialog.DestroyWidget;
begin
  FInitialFocus := nil;
  inherited DestroyWidget;
  { a root made for the dialog ends with it }
  if FTempRoot <> nil then
    FTempRoot.DestroyWidget;
end;

function TDialog.Body(AMaster: TFrame): TMisc;
begin
  Result := nil;
end;

procedure TDialog.ButtonBox;
var
  Box: TFrame;
begin
  Box := TFrame.Create(Self);
  TButton.Create(Box, ['text', 'OK', 'width', 10, 'command', @Ok,
    'default', 'active']).Pack(['side', 'left', 'padx', 5, 'pady', 5]);
  TButton.Create(Box, ['text', 'Cancel', 'width', 10, 'command',
    @Cancel]).Pack(['side', 'left', 'padx', 5, 'pady', 5]);
  Bind('<Return>', @Ok);
  Bind('<Escape>', @Cancel);
  Box.Pack;
end;

procedure TDialog.Ok;
begin
  if not Validate then
  begin
    { put focus back }
    FInitialFocus.FocusSet;
    Exit;
  end;
  Withdraw;
  UpdateIdleTasks;
  try
    { the window goes in any case }
    Apply;
  finally
    Cancel;
  end;
end;

procedure TDialog.Cancel;
begin
  { put focus back to the parent window }
  if FParent <> nil then
    FParent.FocusSet;
  DestroyWidget;
end;

function TDialog.Validate: Boolean;
begin
  { override }
  Result := True;
end;

procedure TDialog.Apply;
begin
  { override }
end;

{ N // 2 }
function Half(N: Integer): Integer;
begin
  { rounds down, also for a negative number }
  Result := SarLongint(N, 1);
end;

{ Place a toplevel window at the center of parent or screen. It is a Python
  implementation of ::tk::PlaceWindow. }
procedure PlaceDialogWindow(W: TToplevel; Parent: TMisc);
var
  MinWidth, MinHeight, MaxWidth, MaxHeight, X, Y, VRootX,
    VRootY: Integer;
begin
  { Remain invisible while we figure out the geometry }
  W.Withdraw;
  { the size is known only when Tk has laid out the window }
  { Actualize geometry information }
  W.UpdateIdleTasks;
  MinWidth := W.WinfoReqWidth;
  MinHeight := W.WinfoReqHeight;
  MaxWidth := W.WinfoVRootWidth;
  MaxHeight := W.WinfoVRootHeight;
  if (Parent <> nil) and Parent.WinfoIsMapped then
  begin
    { in the middle of the parent, but not over the edge of the screen }
    X := Parent.WinfoRootX + Half(Parent.WinfoWidth - MinWidth);
    Y := Parent.WinfoRootY + Half(Parent.WinfoHeight - MinHeight);
    VRootX := W.WinfoVRootX;
    VRootY := W.WinfoVRootY;
    X := Min(X, VRootX + MaxWidth - MinWidth);
    X := Max(X, VRootX);
    Y := Min(Y, VRootY + MaxHeight - MinHeight);
    Y := Max(Y, VRootY);
    if W.WindowingSystem = 'aqua' then
      { Avoid the native menu bar which sits on top of everything. }
      Y := Max(Y, 22);
  end
  else
  begin
    { in the middle of the screen }
    X := Half(W.WinfoScreenWidth - MinWidth);
    Y := Half(W.WinfoScreenHeight - MinHeight);
  end;
  W.MaxSize(MaxWidth, MaxHeight);
  W.Geometry(Format('+%d+%d', [X, Y]));
  { Become visible at the desired location }
  W.Deiconify;
end;

procedure SetupDialogWindow(W: TToplevel);
begin
  { the way to mark a dialog differs among the systems }
  if W.WindowingSystem = 'aqua' then
    W.Tk.Call(['::tk::unsupported::MacWindowStyle', 'style', W,
      'moveableModal', ''])
  else if W.WindowingSystem = 'x11' then
    W.Attributes(['-type', 'dialog']);
end;

{ ---- Questions ---- }

constructor TQueryDialog.Create(AKind: TQueryKind;
  const ATitle, APrompt: string; const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
  AParent: TMisc;

  { takes an option out of Cnf; None if it is not there }
  function Take(const Key: string): TTkValue;
  begin
    Result := TkNone;
    if Cnf.HasKey(Key) then
      Result := Cnf[Key];
    Cnf.Remove(Key);
  end;

begin
  Cnf := TkCnfMerge(Pairs);
  FKind := AKind;
  FPrompt := APrompt;
  FMinValue := Take('minvalue');
  FMaxValue := Take('maxvalue');
  FInitialValue := Take('initialvalue');
  FShow := TkNone;
  if AKind = qkString then
    FShow := Take('show');
  AParent := Take('parent').O as TMisc;
  { what is left over is not known here }
  if Cnf.Count > 0 then
    raise EPyTypeError.Create('unexpected keyword argument ''' +
      Cnf.KeyAt(0) + '''');
  inherited Create(AParent, ATitle);
end;

procedure TQueryDialog.DestroyWidget;
begin
  { the widgets are gone after this }
  FEntry := nil;
  inherited DestroyWidget;
end;

function TQueryDialog.Body(AMaster: TFrame): TMisc;
begin
  TLabel.Create(AMaster, ['text', FPrompt, 'justify', 'left']).Grid(
    ['row', 0, 'padx', 5, 'sticky', 'w']);
  FEntry := TEntry.Create(AMaster, ['name', 'entry']);
  FEntry.Grid(['row', 1, 'padx', 5, 'sticky', 'we']);
  if not FInitialValue.IsNone then
  begin
    { the old value is selected, so that typing replaces it }
    FEntry.Insert(0, FInitialValue.AsStr);
    FEntry.SelectRange(0, 'end');
  end;
  if not FShow.IsNone then
    { for passwords: this character is shown instead of the text }
    FEntry.Configure(['show', FShow]);
  Result := FEntry;
end;

function TQueryDialog.GetResult: TTkValue;
begin
  case FKind of
    { both raise an error for a text that is no number }
    qkInteger: Result := GetInt(FEntry.Get);
    qkFloat: Result := GetDouble(FEntry.Get);
  else
    Result := FEntry.Get;
  end;
end;

{ A < B, for numbers and for texts }
function Less(const A, B: TTkValue): Boolean;
begin
  if (A.Kind = tvStr) and (B.Kind = tvStr) then
    Result := CompareStr(A.S, B.S) < 0
  else if (A.Kind in [tvInt, tvBool]) and (B.Kind in [tvInt, tvBool]) then
    Result := A.I < B.I
  else
    Result := A.AsFloat < B.AsFloat;
end;

function TQueryDialog.Validate: Boolean;
const
  ErrorMessage: array[TQueryKind] of string = ('Not an integer.',
    'Not a floating point value.', '');
var
  Res: TTkValue;
begin
  Result := False;
  { the dialog stays open after each of these messages }
  try
    Res := GetResult;
  except
    on EPyValueError do
    begin
      ShowWarning('Illegal value', ErrorMessage[FKind] + #10 +
        'Please try again', ['parent', Self]);
      Exit;
    end;
  end;
  if not FMinValue.IsNone and Less(Res, FMinValue) then
  begin
    ShowWarning('Too small', 'The allowed minimum value is ' +
      FMinValue.AsStr + '. Please try again.', ['parent', Self]);
    Exit;
  end;
  if not FMaxValue.IsNone and Less(FMaxValue, Res) then
  begin
    ShowWarning('Too large', 'The allowed maximum value is ' +
      FMaxValue.AsStr + '. Please try again.', ['parent', Self]);
    Exit;
  end;
  { the answer, read when the dialog has closed }
  Value := Res;
  Result := True;
end;

function Ask(Kind: TQueryKind; const Title, Prompt: string;
  const Pairs: array of TTkValue): TTkValue;
var
  D: TQueryDialog;
begin
  D := TQueryDialog.Create(Kind, Title, Prompt, Pairs);
  try
    { None if the user has cancelled }
    Result := D.Value;
  finally
    D.Free;
  end;
end;

function AskInteger(const Title, Prompt: string;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := Ask(qkInteger, Title, Prompt, Pairs);
end;

function AskInteger(const Title, Prompt: string): TTkValue;
begin
  Result := Ask(qkInteger, Title, Prompt, []);
end;

function AskFloat(const Title, Prompt: string;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := Ask(qkFloat, Title, Prompt, Pairs);
end;

function AskFloat(const Title, Prompt: string): TTkValue;
begin
  Result := Ask(qkFloat, Title, Prompt, []);
end;

function AskString(const Title, Prompt: string;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := Ask(qkString, Title, Prompt, Pairs);
end;

function AskString(const Title, Prompt: string): TTkValue;
begin
  Result := Ask(qkString, Title, Prompt, []);
end;

end.
