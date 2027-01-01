unit Tkinter;

{ Tkinter - Free Pascal port of Python's tkinter: windows, buttons, menus,
  entry fields, lists, text and drawing through Tcl/Tk, without Lazarus.

  Translated from CPython 3.12: Modules/_tkinter.c (TTkApp and the
  conversion of values) and Lib/tkinter/__init__.py (the rest), in that
  order. The unit TclTk loads the Tcl and Tk libraries at run time; its
  header says which to install. The other modules of the package are the
  units TkTtk, TkConstants, TkFont, TkCommonDialog, TkMessageBox,
  TkColorChooser, TkFileDialog, TkSimpleDialog, TkDialog, TkScrolledText
  and TkDnd.

    var
      Root: TTk;
    begin
      Root := TTk.Create;
      TLabel.Create(Root, ['text', 'Hello']).Pack(['padx', 20]);
      TButton.Create(Root, ['text', 'Quit', 'command', @Root.Quit]).Pack;
      Root.MainLoop;
      Root.Free;
    end.

  How Python is written here:
  - Names are the Python names in PascalCase (winfo_width is WinfoWidth)
    and classes have a T in front. Where Pascal reserves the name:
    destroy() is DestroyWidget, set() is SetValue, raise is TkRaise or
    Lift, Canvas.type() and Menu.type() are ItemType, Image.type() is
    ImageType, file is FileName.
  - Keyword arguments are pairs of a name and a value in brackets:
    Pack(['side', 'left', 'padx', 5]). A value is a TTkValue, which takes
    a string, a number, a Boolean, a widget, a variable, an image, a font
    and the address of a routine by itself; TkTuple([...]) is a tuple or
    a list, TkDict([...]) a dict, TkNone None. Python's from_ and class_
    may be written with or without the underscore.
  - Results that have no fixed type are a TTkValue too; it becomes a
    string, a number or a Boolean by assignment, or by AsStr, AsInt,
    AsFloat and AsBool. AsBool is Python's truth of a value, so the
    string '0' is True. V[0] is an item of a tuple, V['text'] of a dict.
  - A callable is a routine or a method in one of four forms: no
    parameters; (const Args: array of TTkValue); the same as a function
    of TTkValue; or (Event: TTkEvent) for Bind. A handler with no
    parameters may be used everywhere: arguments that Tk passes are
    dropped, where Python raises TypeError. To return 'break' from an
    event handler set Event.Result := 'break'. TkPartial(@Handler, [N])
    does what lambda: handler(n) does.
  - widget['text'] is W['text'], for reading and for writing.
  - A result "None or a tuple of numbers" is an array that may be empty,
    and "None or a widget" is a widget that may be nil.

  Who owns what: a widget, a variable, an image and a font belong to the
  widget they were made with (its master), and Free of the root window
  frees everything. DestroyWidget is Python's destroy(): it closes the
  window and leaves the object in place, so a handler may destroy its own
  widget and a dialog can still be asked for its result. Free does both,
  for the widget and all inside it; never call it from a handler of that
  widget. Closing a window by its title bar calls DestroyWidget.

  Differences:
  - An exception in a handler is reported by ReportCallbackException of
    the root, as in Python: to the standard error, without a traceback.
    OnCallbackException replaces that. EAbort is dropped silently.
    SystemExit (ESystemExit of the unit Sys, or ETkExit) ends MainLoop,
    and comes out of it.
  - Fields of an event that Tk does not know are 0 or '', where Python has
    the text '??'; Defined tells. EventRepr is repr(event).
  - An int outside Int64 comes from Tcl as its digits (tvBigInt).
  - AsStr of a tuple is the text of the Tcl list ('a b'), and Repr is
    repr(). StringVar.get() gives the repr of a tuple, as in Python.
  - Names of Tcl commands are a number and "callback", for Pascal has no
    names of routines at run time.
  - readprofile reads .Tk.tcl files itself, and hands .Tk.py files to
    TkProfileHook, because running Python is not the work of this unit.
  - The classes Pack, Place and Grid as options of a new widget are the
    options 'Pack', 'Place' and 'Grid': ['text', 'A', 'Pack',
    TkDict(['side', 'left'])].
  - The event hook, which keeps windows alive while Python waits for a line
    at its prompt, is TkEventHook; TkInput reads a line with it.
  - Where Python has two names for a method, the longer one is here:
    SelectionSet, PaneConfigure, WindowConfigure, PackPropagate. SendTo is
    send(), and wm_title() and the like are Title.
  - The mixin classes Wm, Pack, Place, Grid, XView and YView are bases:
    TWm for TTk and TToplevel, TWidget for the three layouts,
    TXViewWidget and TXYViewWidget.
  - Calls from other threads are carried out by the thread that runs
    MainLoop, as in CPython; EPyRuntimeError if none does within a second.
    On macOS the windows have to belong to the main thread of a program.
  - Floating-point exceptions are masked while Tcl runs, for C libraries
    rely on that, and as they were in handlers. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Math, PyTypes, PyErrors, TclTk;

const
  TkVersionWanted = '8.6';
  { flags for DoOneEvent and the masks of file handlers }
  DONT_WAIT = TCL_DONT_WAIT;
  WINDOW_EVENTS = TCL_WINDOW_EVENTS;
  FILE_EVENTS = TCL_FILE_EVENTS;
  TIMER_EVENTS = TCL_TIMER_EVENTS;
  IDLE_EVENTS = TCL_IDLE_EVENTS;
  ALL_EVENTS = TCL_ALL_EVENTS;
  READABLE = TCL_READABLE;
  WRITABLE = TCL_WRITABLE;
  EXCEPTION_ = TCL_EXCEPTION;

type
  { TclError }
  ETclError = class(EPyError)
    function PyName: string; override;
  end;

  { SystemExit, from the Tcl command exit. Code is the exit status. }
  ETkExit = class(EPyError)
  public
    Code: Integer;
    function PyName: string; override;
  end;

  TTkEvent = class;
  TMisc = class;
  TTk = class;

  { Whatever stands for its name in a Tcl command: a widget, a variable, an
    image, a font. }
  TTkObject = class
  private
    FOwner: TMisc;
  protected
    { AOwner frees it }
    procedure SetOwner(AOwner: TMisc);
  public
    destructor Destroy; override;
    { __str__ }
    function TclName: string; virtual; abstract;
    { the widget it belongs to }
    property Owner: TMisc read FOwner;
  end;

  TTkKind = (tvNone, tvBool, tvInt, tvBigInt, tvFloat, tvStr, tvBytes,
    tvTuple, tvDict, tvObj, tvObject, tvCallback);

  { A Tcl_Obj that has no Python type of its own (_tkinter.Tcl_Obj) }
  ITclObj = interface
    ['{6E0F6B0A-6A2C-4B53-8C35-0F0A2F6C1D01}']
    function Obj: PTclObj;
    function TypeName: string;
    function Text: string;
  end;

  { a value of Python on its way to or from Tcl }
  TTkValue = record
  private
    function GetAt(const Index: TTkValue): TTkValue;
  public
    Kind: TTkKind;
    { str (UTF-8), bytes, or the digits of tvBigInt }
    S: string;
    { the items of a tuple; the keys and values of a dict, by turns }
    Items: array of TTkValue;
    { ITclObj or ITkCallback }
    Intf: IInterface;
    { tvBool, tvInt }
    I: Int64;
    { tvFloat }
    F: Double;
    { tvObject }
    O: TTkObject;
    function IsNone: Boolean;
    { repr() }
    function Repr: string;
    { str() }
    function AsStr: string;
    { int(), float(), bool() }
    function AsInt: Int64;
    function AsFloat: Double;
    function AsBool: Boolean;
    { the number of items of a tuple or keys of a dict }
    function Count: Integer;
    { of a dict }
    function KeyAt(Index: Integer): string;
    function ValueAt(Index: Integer): TTkValue;
    function HasKey(const Key: string): Boolean;
    procedure Put(const Key: string; const Value: TTkValue);
    procedure Remove(const Key: string);
    { an item of a tuple by its number, of a dict by its key }
    property At[const Index: TTkValue]: TTkValue read GetAt; default;

    class operator :=(A: Int64): TTkValue;
    class operator :=(const A: string): TTkValue;
    class operator :=(A: Boolean): TTkValue;
    class operator :=(A: Double): TTkValue;
    class operator :=(A: TTkObject): TTkValue;
    class operator :=(const A: TStringArray): TTkValue;
    class operator :=(const A: TTkValue): string;
    class operator :=(const A: TTkValue): Int64;
    class operator :=(const A: TTkValue): LongInt;
    class operator :=(const A: TTkValue): Double;
    class operator :=(const A: TTkValue): Boolean;
  end;
  TTkValueArray = array of TTkValue;
  TMiscArray = array of TMisc;

  { the forms of a callable: methods, and routines outside a class }
  TTkCommandMethod = procedure of object;
  TTkArgsMethod = procedure(const Args: array of TTkValue) of object;
  TTkFuncMethod = function(const Args: array of TTkValue): TTkValue
    of object;
  TTkEventMethod = procedure(Event: TTkEvent) of object;
  TTkCommandProc = procedure;
  TTkArgsProc = procedure(const Args: array of TTkValue);
  TTkFuncProc = function(const Args: array of TTkValue): TTkValue;
  TTkEventProc = procedure(Event: TTkEvent);


  { a callable }
  ITkCallback = interface
    ['{6E0F6B0A-6A2C-4B53-8C35-0F0A2F6C1D02}']
    { True: it takes a TTkEvent, by InvokeEvent }
    function WantsEvent: Boolean;
    function Invoke(const Args: TTkValueArray): TTkValue;
    procedure InvokeEvent(Event: TTkEvent);
  end;

  TTkApp = class;

  { _tkinter.TkttType }
  TTkTimerToken = class
  private
    FApp: TTkApp;
    FToken: Pointer;
    FFunc: ITkCallback;
  public
    destructor Destroy; override;
    procedure DeleteTimerHandler;
  end;

  { _tkinter.tkapp: an interpreter }
  TTkApp = class
  private
    FInterp: PTclInterp;
    FThreadId: Pointer;
    FWantObjects: Boolean;
    FDispatching: Boolean;
    FTimers: TFPList;
    FTrace: ITkCallback;
    procedure Trace(const Command: array of TTkValue);
    procedure AppInit(WithTk: Boolean);
    function FromObj(Value: PTclObj): TTkValue;
    function AsObj(const V: TTkValue): PTclObj;
    function ObjectResult: TTkValue;
    procedure RaiseTclError;
    function Elsewhere: Boolean;
    procedure RunInThread(AJob: TObject);
    function DoCall(const Args: TTkValueArray): TTkValue;
    function DoGetVar(const Name1, Name2: string; Flags: Integer): TTkValue;
    procedure DoSetVar(const Name1, Name2: string; const Value: TTkValue;
      Flags: Integer);
    procedure DoUnsetVar(const Name1, Name2: string; Flags: Integer);
    procedure DoCreateCommand(const Name: string; const Func: ITkCallback);
    procedure DoDeleteCommand(const Name: string);
    procedure CheckThread;
    function EvalResult(Code: LongInt; Saved: TFPUExceptionMask): string;
  public
    { _tkinter.create }
    constructor Create(const ScreenName, BaseName, AClassName: string;
      Interactive: Boolean = False; AWantObjects: Boolean = True;
      WantTk: Boolean = True; Sync: Boolean = False; const Use: string = '');
    destructor Destroy; override;
    function Call(const Args: array of TTkValue): TTkValue;
    function CallArray(const Args: TTkValueArray): TTkValue;
    function Eval(const Script: string): string;
    function EvalFile(const FileName: string): string;
    function RecordScript(const Script: string): string;
    procedure AddErrorInfo(const Msg: string);
    function ExprString(const S: string): string;
    function ExprLong(const S: string): Int64;
    function ExprDouble(const S: string): Double;
    function ExprBoolean(const S: string): Boolean;
    procedure CreateCommand(const Name: string; const Func: TTkValue);
    procedure DeleteCommand(const Name: string);
    function GetVar(const Name: string; const Index: string = ''): TTkValue;
    function GlobalGetVar(const Name: string;
      const Index: string = ''): TTkValue;
    procedure SetVar(const Name: string; const Value: TTkValue);
    procedure SetVar(const Name, Index: string; const Value: TTkValue);
    procedure GlobalSetVar(const Name: string; const Value: TTkValue);
    procedure GlobalSetVar(const Name, Index: string;
      const Value: TTkValue);
    procedure UnsetVar(const Name: string; const Index: string = '');
    procedure GlobalUnsetVar(const Name: string; const Index: string = '');
    function GetInt(const V: TTkValue): Int64;
    function GetDouble(const V: TTkValue): Double;
    function GetBoolean(const V: TTkValue): Boolean;
    { splitlist: a tuple }
    function SplitList(const V: TTkValue): TTkValue;
    { the same, each item as str() }
    function SplitStrings(const V: TTkValue): TStringArray;
    procedure CreateFileHandler(Fd, Mask: Integer; const Func: TTkValue);
    procedure DeleteFileHandler(Fd: Integer);
    { The token belongs to the interpreter. }
    function CreateTimerHandler(Milliseconds: Integer;
      const Func: TTkValue): TTkTimerToken;
    procedure MainLoop(Threshold: Integer = 0);
    function DoOneEvent(Flags: Integer = 0): Boolean;
    procedure Quit;
    function InterpAddr: Pointer;
    procedure LoadTk;
    procedure WillDispatch;
    { Func gets each Tcl command as a tuple before it runs. TkNone ends
      that. }
    procedure SetTrace(const Func: TTkValue);
    { TkNone, or what SetTrace got }
    function GetTrace: TTkValue;
    property WantObjects: Boolean read FWantObjects write FWantObjects;
  end;

  { tkinter.EventType, in the order of its values from '2' }
  TEventType = (etUnknown, etKeyPress, etKeyRelease, etButtonPress,
    etButtonRelease, etMotion, etEnter, etLeave, etFocusIn, etFocusOut,
    etKeymap, etExpose, etGraphicsExpose, etNoExpose, etVisibility,
    etCreate, etDestroy, etUnmap, etMap, etMapRequest, etReparent,
    etConfigure, etConfigureRequest, etGravity, etResizeRequest,
    etCirculate, etCirculateRequest, etProperty, etSelectionClear,
    etSelectionRequest, etSelection, etColormap, etClientMessage,
    etMapping, etVirtualEvent, etActivate, etDeactivate, etMouseWheel);

  { tkinter.Event. It lives as long as the handler runs. }
  TTkEvent = class
  private
    FRaw: array[0..18] of string;
    FTk: TTkApp;
    function IntField(Index: Integer): Int64;
    procedure Fill(ARoot: TMisc; const Args: TTkValueArray);
  public
    Serial, Num, Height, KeyCode, State, Width, X, Y, KeySymNum, XRoot,
      YRoot, Delta: Integer;
    Time: Int64;
    Focus, SendEvent: Boolean;
    { the character of a key, and its name }
    Char, KeySym: string;
    { etUnknown: TypeText has what Tk gave }
    EventType: TEventType;
    TypeText: string;
    { nil for a window that is no widget of this program: WidgetName }
    Widget: TMisc;
    WidgetName: string;
    { what the handler returns; 'break' stops other handlers }
    Result: TTkValue;
    { False where Python's field is '??' or missing. Field is the Python
      name: num, focus, height, keycode, state, time, width, x, y, char,
      send_event, keysym, keysym_num, x_root, y_root }
    function Defined(const Field: string): Boolean;
    { the text that Tk gave, by the same names }
    function RawText(const Field: string): string;
    { repr() }
    function EventRepr: string;
  end;

  TTraceInfo = record
    { the operations, and the name of the Tcl command }
    Modes: TStringArray;
    Command: string;
  end;
  TTraceInfoArray = array of TTraceInfo;

  { tkinter.Variable }
  TVariable = class(TTkObject)
  private
    FTk: TTkApp;
    FRoot: TTk;
    FName: string;
    FTclCommands: TStringArray;
    function RegisterFunc(const Callback: TTkValue): string;
    procedure DropCommand(const CbName: string);
  protected
    procedure Setup(AMaster: TMisc; const AValue: TTkValue;
      const AName: string);
    function DefaultValue: TTkValue; virtual;
  public
    { AMaster may be nil: the default root. AName '' makes a new name. }
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const AValue: TTkValue;
      const AName: string = '');
    destructor Destroy; override;
    function TclName: string; override;
    procedure SetValue(const AValue: TTkValue); virtual;
    procedure Initialize(const AValue: TTkValue);
    function Get: TTkValue;
    { Mode: 'read', 'write', 'unset' or 'array', or a tuple of them. The
      callback gets the name, the index and the mode. }
    function TraceAdd(const Mode, Callback: TTkValue): string;
    procedure TraceRemove(const Mode: TTkValue; const CbName: string);
    function TraceInfo: TTraceInfoArray;
    { the older forms, with 'r', 'w' and 'u' }
    function TraceVariable(const Mode: string;
      const Callback: TTkValue): string;
    procedure TraceVDelete(const Mode, CbName: string);
    function TraceVInfo: TTraceInfoArray;
    { __eq__ }
    function SameAs(Other: TVariable): Boolean;
    property Tk: TTkApp read FTk;
  end;

  TStringVar = class(TVariable)
  private
    procedure Put(const AValue: string);
  public
    function Get: string;
    property Value: string read Get write Put;
  end;

  TIntVar = class(TVariable)
  private
    procedure Put(AValue: Int64);
  protected
    function DefaultValue: TTkValue; override;
  public
    function Get: Int64;
    property Value: Int64 read Get write Put;
  end;

  TDoubleVar = class(TVariable)
  private
    procedure Put(AValue: Double);
  protected
    function DefaultValue: TTkValue; override;
  public
    function Get: Double;
    property Value: Double read Get write Put;
  end;

  TBooleanVar = class(TVariable)
  private
    procedure Put(AValue: Boolean);
  protected
    function DefaultValue: TTkValue; override;
  public
    procedure SetValue(const AValue: TTkValue); override;
    function Get: Boolean;
    property Value: Boolean read Get write Put;
  end;

  TPatchLevel = record
    Major, Minor, Micro: Integer;
    ReleaseLevel: string;
    Serial: Integer;
    function AsStr: string;
  end;

  { tkinter.Misc: what every widget and the root have }
  TMisc = class(TTkObject)
  private
    FOwned: TFPList;
    FChildren: TStringList;
    FLastChildIds: TStringList;
    FTclCommands: TStringArray;
    FMaster: TMisc;
    FAlive: Boolean;
    function GetItem(const Key: string): TTkValue;
    procedure SetItem(const Key: string; const Value: TTkValue);
    function WindowOrNil(const V: TTkValue): TMisc;
    function DisplayOf(ADisplay: TMisc; Given: Boolean): TTkValueArray;
    procedure ForgetCommands;
    function DoAfter(const Delay: TTkValue; const Func: TTkValue;
      const Args: array of TTkValue): string;
    function WinfoText(const What: string): string;
    function WinfoInt(const What: string): Integer;
    procedure CloseChildren;
  protected
    FTk: TTkApp;
    FW: string;
    function OptionsOf(const Cnf: TTkValue): TTkValueArray;
    { _options }
    function Options(const Pairs: array of TTkValue): TTkValueArray;
    { self.tk.call(self._w, ...) }
    function WCall(const Args: array of TTkValue): TTkValue;
    function WCallCat(const Args: array of TTkValue;
      const More: TTkValueArray): TTkValue;
    function GetInts(const V: TTkValue): TIntArray;
    function GetDoubles(const V: TTkValue): TDoubleArray;
    function Slaves(const Manager: string): TMiscArray;
    function WindowList(const V: TTkValue): TMiscArray;
    function DoBind(const What: array of TTkValue; const Sequence: string;
      const Func: TTkValue; Add: Boolean;
      NeedCleanup: Boolean = True): TTkValue;
    procedure DoUnbind(const What: array of TTkValue;
      const FuncId: string);
    { _configure with a cnf that is not None }
    function DoConfigure(const Cmd: array of TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    { _getconfigure, _getconfigure1 }
    function GetConfigure(const Cmd: array of TTkValue): TTkValue;
    function GetConfigure1(const Cmd: array of TTkValue;
      const Option: string): TTkValue;
    function InfoDict(const Manager: string): TTkValue;
    function GridConfigureLine(const Command: string; const Index: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    { the window that pack, place and grid work on }
    function LayoutName: string; virtual;
    { closes the window without calling overridden methods }
    procedure CloseWindow; virtual;
    procedure ForgetChild(Child: TMisc); virtual;
    procedure FreeOwned;
  public
    constructor CreateBare;
    destructor Destroy; override;
    { destroy() }
    procedure DestroyWidget; virtual;
    procedure DeleteCommand(const Name: string);
    function TkStrictMotif(Flag: Boolean): Boolean;
    procedure TkBisque;
    procedure TkSetPalette(const Args: array of TTkValue);
    procedure WaitVariable(const Name: TTkValue);
    procedure WaitWindow(Window: TMisc = nil);
    procedure WaitVisibility(Window: TMisc = nil);
    procedure SetVar(const Name: string; const Value: TTkValue);
    function GetVar(const Name: string): TTkValue;
    function GetInt(const S: TTkValue): Int64;
    function GetDouble(const S: TTkValue): Double;
    function GetBoolean(const S: TTkValue): Boolean;
    procedure FocusSet;
    procedure Focus;
    procedure FocusForce;
    function FocusGet: TMisc;
    function FocusDisplayOf: TMisc;
    function FocusLastFor: TMisc;
    procedure TkFocusFollowsMouse;
    function TkFocusNext: TMisc;
    function TkFocusPrev: TMisc;
    { sleep }
    procedure After(Ms: Integer);
    { The result is an identifier for AfterCancel. }
    function After(Ms: Integer; const Func: TTkValue): string;
    function After(Ms: Integer; const Func: TTkValue;
      const Args: array of TTkValue): string;
    function AfterIdle(const Func: TTkValue): string;
    procedure AfterCancel(const Id: string);
    procedure Bell(ADisplay: TMisc = nil);
    function ClipboardGet(const Pairs: array of TTkValue): string;
    function ClipboardGet: string;
    procedure ClipboardClear;
    procedure ClipboardAppend(const S: string);
    procedure ClipboardAppend(const S: string;
      const Pairs: array of TTkValue);
    function GrabCurrent: TMisc;
    procedure GrabRelease;
    procedure GrabSet;
    procedure GrabSetGlobal;
    { '', 'local' or 'global' }
    function GrabStatus: string;
    procedure OptionAdd(const Pattern: string; const Value: TTkValue);
    procedure OptionAdd(const Pattern: string;
      const Value, Priority: TTkValue);
    procedure OptionClear;
    function OptionGet(const Name, AClassName: string): string;
    procedure OptionReadFile(const FileName: string);
    procedure SelectionClear; virtual;
    function SelectionGet: string;
    function SelectionGet(const Pairs: array of TTkValue): string;
    procedure SelectionHandle(const Command: TTkValue;
      const Pairs: array of TTkValue);
    procedure SelectionOwn;
    procedure SelectionOwn(const Pairs: array of TTkValue);
    function SelectionOwnGet: TMisc;
    function SendTo(const Interp, Cmd: string;
      const Args: array of TTkValue): TTkValue;
    procedure Lower(BelowThis: TMisc = nil);
    procedure TkRaise(AboveThis: TMisc = nil);
    procedure Lift(AboveThis: TMisc = nil);
    function InfoPatchLevel: TPatchLevel;
    function WinfoAtom(const Name: string): Int64;
    function WinfoAtomName(Id: Int64): string;
    function WinfoCells: Integer;
    function WinfoChildren: TMiscArray;
    function WinfoClass: string;
    function WinfoColormapFull: Boolean;
    function WinfoContaining(RootX, RootY: Integer): TMisc;
    function WinfoDepth: Integer;
    function WinfoExists: Boolean;
    function WinfoFPixels(const Number: TTkValue): Double;
    function WinfoGeometry: string;
    function WinfoHeight: Integer;
    function WinfoId: Int64;
    function WinfoInterps: TStringArray;
    function WinfoIsMapped: Boolean;
    function WinfoManager: string;
    function WinfoName: string;
    function WinfoParent: string;
    function WinfoPathName(Id: Int64): string;
    function WinfoPixels(const Number: TTkValue): Integer;
    function WinfoPointerX: Integer;
    function WinfoPointerXY: TIntArray;
    function WinfoPointerY: Integer;
    function WinfoReqHeight: Integer;
    function WinfoReqWidth: Integer;
    function WinfoRgb(const Color: string): TIntArray;
    function WinfoRootX: Integer;
    function WinfoRootY: Integer;
    function WinfoScreen: string;
    function WinfoScreenCells: Integer;
    function WinfoScreenDepth: Integer;
    function WinfoScreenHeight: Integer;
    function WinfoScreenMMHeight: Integer;
    function WinfoScreenMMWidth: Integer;
    function WinfoScreenVisual: string;
    function WinfoScreenWidth: Integer;
    function WinfoServer: string;
    function WinfoToplevel: TMisc;
    function WinfoViewable: Boolean;
    function WinfoVisual: string;
    function WinfoVisualId: string;
    { a tuple of (class, depth) or (class, depth, id) }
    function WinfoVisualsAvailable(IncludeIds: Boolean = False): TTkValue;
    function WinfoVRootHeight: Integer;
    function WinfoVRootWidth: Integer;
    function WinfoVRootX: Integer;
    function WinfoVRootY: Integer;
    function WinfoWidth: Integer;
    function WinfoX: Integer;
    function WinfoY: Integer;
    procedure Update;
    procedure UpdateIdleTasks;
    function BindTags: TStringArray;
    procedure BindTags(const Tags: TStringArray);
    { The result is an identifier for Unbind. Add keeps the handlers that
      are there. }
    function Bind(const Sequence: string; const Func: TTkValue;
      Add: Boolean = False): string;
    { the script of a sequence, and the sequences that have one }
    function Bind(const Sequence: string): string;
    function Bind: TStringArray;
    procedure Unbind(const Sequence: string; const FuncId: string = '');
    function BindAll(const Sequence: string; const Func: TTkValue;
      Add: Boolean = False): string;
    procedure UnbindAll(const Sequence: string);
    function BindClass(const AClassName, Sequence: string;
      const Func: TTkValue; Add: Boolean = False): string;
    procedure UnbindClass(const AClassName, Sequence: string);
    procedure MainLoop(N: Integer = 0);
    procedure Quit;
    function WindowingSystem: string;
    { EPyKeyError if there is no such widget }
    function NameToWidget(const Name: string): TMisc;
    { register(): the name of a Tcl command that calls Func }
    function RegisterFunc(const Func: TTkValue; Subst: Boolean = False;
      NeedCleanup: Boolean = True): string;
    function Root: TTk;
    { configure(**kw); also configure() and configure('name') }
    procedure Configure(const Pairs: array of TTkValue); virtual;
    procedure Config(const Pairs: array of TTkValue);
    function Configure: TTkValue;
    function Configure(const Option: string): TTkValue;
    function CGet(const Key: string): TTkValue; virtual;
    function Keys: TStringArray;
    { __str__: the path name }
    function TclName: string; override;
    { repr() }
    function WidgetRepr: string;
    function PackPropagate: Boolean;
    procedure PackPropagate(Flag: Boolean);
    function PackSlaves: TMiscArray;
    function PlaceSlaves: TMiscArray;
    procedure GridAnchor(const Anchor: string);
    function GridBBox: TIntArray;
    function GridBBox(Column, Row: Integer): TIntArray;
    function GridBBox(Column, Row, Col2, Row2: Integer): TIntArray;
    { without pairs or with one name: the values }
    function GridColumnConfigure(const Index: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    procedure ColumnConfigure(const Index: TTkValue;
      const Pairs: array of TTkValue);
    function GridRowConfigure(const Index: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    procedure RowConfigure(const Index: TTkValue;
      const Pairs: array of TTkValue);
    function GridLocation(const X, Y: TTkValue): TIntArray;
    function GridPropagate: Boolean;
    procedure GridPropagate(Flag: Boolean);
    { columns, rows }
    function GridSize: TIntArray;
    { Row or Column below 0: any }
    function GridSlaves(Row: Integer = -1; Column: Integer = -1): TMiscArray;
    procedure EventAdd(const VirtualEvent: string;
      const Sequences: array of string);
    procedure EventDelete(const VirtualEvent: string;
      const Sequences: array of string);
    procedure EventGenerate(const Sequence: string);
    procedure EventGenerate(const Sequence: string;
      const Pairs: array of TTkValue);
    function EventInfo(const VirtualEvent: string = ''): TStringArray;
    function ImageNames: TStringArray;
    function ImageTypes: TStringArray;
    { an option: W['text'] }
    property Items[const Key: string]: TTkValue read GetItem
      write SetItem; default;
    { the interpreter }
    property Tk: TTkApp read FTk;
    property Master: TMisc read FMaster;
    { False after DestroyWidget }
    property Alive: Boolean read FAlive;
    { the children by name, in the order they were made }
    property Children: TStringList read FChildren;
  end;

  TMiscClass = class of TMisc;
  TBaseWidgetClass = class of TBaseWidget;

  { tkinter.BaseWidget }
  TBaseWidget = class(TMisc)
  private
    FName: string;
    FWidgetName: string;
    { the window belongs to Tcl, and closing this object leaves it }
    FBorrowed: Boolean;
  protected
    procedure Setup(AMaster: TMisc; var Cnf: TTkValue); virtual;
    { BaseWidget.__init__ }
    procedure Build(AMaster: TMisc; const AWidgetName: string;
      const Pairs: array of TTkValue);
    procedure BuildExtra(AMaster: TMisc; const AWidgetName: string;
      Cnf: TTkValue; const Extra: TTkValueArray);
    procedure CloseWindow; override;
  public
    { an object for a window that is there already, such as the part of a
      widget that a Tcl script has made. AName is its name in the window
      AMaster. Without OwnsWindow, DestroyWidget and Free leave it. }
    constructor CreateAttached(AMaster: TMisc; const AName: string;
      OwnsWindow: Boolean = True);
    procedure DestroyWidget; override;
    { the last part of the path name, and the Tk command that made it }
    property Name: string read FName;
    property WidgetName: string read FWidgetName;
  end;

  { tkinter.Wm: a window with a title }
  TWm = class(TBaseWidget)
  private
    function WmCall(const Args: array of TTkValue): TTkValue;
  public
    function Aspect: TIntArray;
    procedure Aspect(MinNumer, MinDenom, MaxNumer, MaxDenom: Integer);
    { without arguments: all; with a name: its value; with pairs: sets }
    function Attributes(const Args: array of TTkValue): TTkValue;
    function Client(const AName: string): string;
    procedure ColormapWindows(const Windows: array of TMisc);
    procedure WmCommand(const Value: string);
    procedure Deiconify;
    function FocusModel(const Model: string = ''): string;
    procedure WmForget(Window: TMisc);
    function Frame: string;
    function Geometry: string;
    procedure Geometry(const NewGeometry: string);
    function WmGrid: TIntArray;
    procedure WmGrid(BaseWidth, BaseHeight, WidthInc, HeightInc: Integer);
    function Group(PathName: TMisc = nil): string;
    procedure IconBitmap(const Bitmap: string; const Default: string = '');
    procedure Iconify;
    procedure IconMask(const Bitmap: string);
    function IconName: string;
    procedure IconName(const NewName: string);
    procedure IconPhoto(Default: Boolean; const Images: array of TTkValue);
    procedure IconPosition(X, Y: Integer);
    procedure IconWindow(PathName: TMisc);
    procedure Manage(Widget: TMisc);
    function MaxSize: TIntArray;
    procedure MaxSize(Width, Height: Integer);
    function MinSize: TIntArray;
    procedure MinSize(Width, Height: Integer);
    function OverrideRedirect: Boolean;
    procedure OverrideRedirect(Flag: Boolean);
    function PositionFrom(const Who: string = ''): string;
    procedure Protocol(const AName: string; const Func: TTkValue);
    function Protocol(const AName: string): string;
    procedure Resizable(Width, Height: Boolean);
    function Resizable: TTkValue;
    function SizeFrom(const Who: string = ''): string;
    function State: string; overload;
    procedure State(const NewState: string); overload;
    function Title: string;
    procedure Title(const S: string);
    procedure Transient(AMaster: TMisc);
    function Transient: string;
    procedure Withdraw;
  end;

  TTkExceptionEvent = procedure(ARoot: TTk; E: Exception) of object;

  { tkinter.Tk: the first window of a program, and its interpreter }
  TTk = class(TWm)
  private
    FTkLoaded: Boolean;
    FTemporary: Boolean;
    FWindowingSystem: string;
    FOnCallbackException: TTkExceptionEvent;
    procedure FinishLoad;
    procedure ReadProfile(const BaseName, AClassName: string);
  protected
    procedure CloseWindow; override;
  public
    constructor Create;
    constructor Create(const ScreenName, BaseName: string;
      const AClassName: string = 'Tk'; UseTk: Boolean = True;
      Sync: Boolean = False; const Use: string = '');
    destructor Destroy; override;
    procedure LoadTk;
    procedure DestroyWidget; override;
    { an exception of a handler }
    procedure ReportCallbackException(E: Exception); virtual;
    property OnCallbackException: TTkExceptionEvent
      read FOnCallbackException write FOnCallbackException;
    { made by GetTempRoot }
    property Temporary: Boolean read FTemporary;
  end;

  { tkinter.Widget: a widget that Pack, Grid or Place puts in its master }
  TWidget = class(TBaseWidget)
  public
    { for a class of one's own, of another Tk command }
    constructor Create(AMaster: TMisc; const AWidgetName: string;
      const Pairs: array of TTkValue);
    procedure Pack;
    procedure Pack(const Pairs: array of TTkValue);
    procedure PackConfigure(const Pairs: array of TTkValue);
    procedure PackForget;
    function PackInfo: TTkValue;
    procedure Place(const Pairs: array of TTkValue);
    procedure PlaceConfigure(const Pairs: array of TTkValue);
    procedure PlaceForget;
    function PlaceInfo: TTkValue;
    procedure Grid;
    procedure Grid(const Pairs: array of TTkValue);
    procedure GridConfigure(const Pairs: array of TTkValue);
    procedure GridForget;
    procedure GridRemove;
    function GridInfo: TTkValue;
  end;

  { a widget with tkinter.XView }
  TXViewWidget = class(TWidget)
  public
    { the ends of the visible part, from 0 to 1 }
    function XView: TDoubleArray;
    { for the command of a scroll bar: @Entry.XViewArgs }
    procedure XViewArgs(const Args: array of TTkValue);
    procedure XViewMoveTo(Fraction: Double);
    { What: 'units' or 'pages' }
    procedure XViewScroll(Number: Integer; const What: string);
  end;

  { a widget with tkinter.XView and tkinter.YView }
  TXYViewWidget = class(TXViewWidget)
  public
    function YView: TDoubleArray;
    procedure YViewArgs(const Args: array of TTkValue);
    procedure YViewMoveTo(Fraction: Double);
    procedure YViewScroll(Number: Integer; const What: string);
  end;

  TToplevel = class(TWm)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TButton = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Flash;
    function Invoke: TTkValue;
  end;

  TCanvas = class(TXYViewWidget)
  private
    { _create }
    function CreateItem(const ItemKind: string; const Args,
      Pairs: array of TTkValue): Integer;
    procedure AddTagBy(const Args: array of TTkValue);
    function FindBy(const Args: array of TTkValue): TIntArray;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure AddTag(const Args: array of TTkValue);
    procedure AddTagAbove(const NewTag: string; const TagOrId: TTkValue);
    procedure AddTagAll(const NewTag: string);
    procedure AddTagBelow(const NewTag: string; const TagOrId: TTkValue);
    procedure AddTagClosest(const NewTag: string; const X, Y: TTkValue);
    procedure AddTagClosest(const NewTag: string;
      const X, Y, Halo, Start: TTkValue);
    procedure AddTagEnclosed(const NewTag: string;
      const X1, Y1, X2, Y2: TTkValue);
    procedure AddTagOverlapping(const NewTag: string;
      const X1, Y1, X2, Y2: TTkValue);
    procedure AddTagWithTag(const NewTag: string; const TagOrId: TTkValue);
    { empty: nothing there }
    function BBox(const Args: array of TTkValue): TIntArray;
    procedure TagUnbind(const TagOrId: TTkValue; const Sequence: string;
      const FuncId: string = '');
    function TagBind(const TagOrId: TTkValue; const Sequence: string;
      const Func: TTkValue; Add: Boolean = False): string;
    function CanvasX(const ScreenX: TTkValue): Double;
    function CanvasX(const ScreenX, GridSpacing: TTkValue): Double;
    function CanvasY(const ScreenY: TTkValue): Double;
    function CanvasY(const ScreenY, GridSpacing: TTkValue): Double;
    { Coords([Item]) reads, Coords([Item, X1, Y1, ...]) sets }
    function Coords(const Args: array of TTkValue): TDoubleArray;
    { The result is the number of the new item. }
    function CreateArc(const Args: array of TTkValue): Integer;
    function CreateArc(const Args, Pairs: array of TTkValue): Integer;
    function CreateBitmap(const Args, Pairs: array of TTkValue): Integer;
    function CreateImage(const Args, Pairs: array of TTkValue): Integer;
    function CreateLine(const Args: array of TTkValue): Integer;
    function CreateLine(const Args, Pairs: array of TTkValue): Integer;
    function CreateOval(const Args: array of TTkValue): Integer;
    function CreateOval(const Args, Pairs: array of TTkValue): Integer;
    function CreatePolygon(const Args: array of TTkValue): Integer;
    function CreatePolygon(const Args, Pairs: array of TTkValue): Integer;
    function CreateRectangle(const Args: array of TTkValue): Integer;
    function CreateRectangle(const Args, Pairs: array of TTkValue): Integer;
    function CreateText(const Args, Pairs: array of TTkValue): Integer;
    function CreateWindow(const Args, Pairs: array of TTkValue): Integer;
    procedure DChars(const Args: array of TTkValue);
    procedure Delete(const Args: array of TTkValue);
    procedure DTag(const Args: array of TTkValue);
    function Find(const Args: array of TTkValue): TIntArray;
    function FindAbove(const TagOrId: TTkValue): TIntArray;
    function FindAll: TIntArray;
    function FindBelow(const TagOrId: TTkValue): TIntArray;
    function FindClosest(const X, Y: TTkValue): TIntArray;
    function FindClosest(const X, Y, Halo, Start: TTkValue): TIntArray;
    function FindEnclosed(const X1, Y1, X2, Y2: TTkValue): TIntArray;
    function FindOverlapping(const X1, Y1, X2, Y2: TTkValue): TIntArray;
    function FindWithTag(const TagOrId: TTkValue): TIntArray;
    { the item with the focus; with an item: gives it the focus }
    function ItemFocus: TTkValue;
    procedure ItemFocus(const TagOrId: TTkValue);
    function GetTags(const TagOrId: TTkValue): TStringArray;
    procedure ICursor(const TagOrId, Idx: TTkValue);
    function Index(const TagOrId, Idx: TTkValue): Integer;
    procedure Insert(const TagOrId, Before: TTkValue; const S: string);
    function ItemCGet(const TagOrId: TTkValue;
      const Option: string): TTkValue;
    { [] : all values; ['fill'] : one; pairs: sets }
    function ItemConfigure(const TagOrId: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    procedure ItemConfig(const TagOrId: TTkValue;
      const Pairs: array of TTkValue);
    procedure TagLower(const TagOrId: TTkValue);
    procedure TagLower(const TagOrId, BelowThis: TTkValue);
    procedure TagRaise(const TagOrId: TTkValue);
    procedure TagRaise(const TagOrId, AboveThis: TTkValue);
    procedure Move(const TagOrId, DX, DY: TTkValue);
    { '' leaves a coordinate as it is }
    procedure MoveTo(const TagOrId, X, Y: TTkValue);
    function PostScript(const Pairs: array of TTkValue): string;
    procedure Scale(const TagOrId, XOrigin, YOrigin, XScale,
      YScale: TTkValue);
    procedure ScanMark(X, Y: Integer);
    procedure ScanDragTo(X, Y: Integer; Gain: Integer = 10);
    procedure SelectAdjust(const TagOrId, Idx: TTkValue);
    procedure SelectClear;
    procedure SelectFrom(const TagOrId, Idx: TTkValue);
    { tvNone: no selection }
    function SelectItem: TTkValue;
    procedure SelectTo(const TagOrId, Idx: TTkValue);
    { '' if there is no such item }
    function ItemType(const TagOrId: TTkValue): string;
  end;

  TCheckbutton = class(TWidget)
  protected
    procedure Setup(AMaster: TMisc; var Cnf: TTkValue); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Deselect;
    procedure Flash;
    function Invoke: TTkValue;
    procedure Select;
    procedure Toggle;
  end;

  TEntry = class(TXViewWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Delete(const First: TTkValue);
    procedure Delete(const First, Last: TTkValue);
    function Get: string;
    procedure ICursor(const Idx: TTkValue);
    function Index(const Idx: TTkValue): Integer;
    procedure Insert(const Idx: TTkValue; const S: string);
    procedure ScanMark(X: Integer);
    procedure ScanDragTo(X: Integer);
    procedure SelectionAdjust(const Idx: TTkValue);
    procedure SelectAdjust(const Idx: TTkValue);
    procedure SelectionClear; override;
    procedure SelectClear;
    procedure SelectionFrom(const Idx: TTkValue);
    procedure SelectFrom(const Idx: TTkValue);
    function SelectionPresent: Boolean;
    function SelectPresent: Boolean;
    procedure SelectionRange(const First, Last: TTkValue);
    procedure SelectRange(const First, Last: TTkValue);
    procedure SelectionTo(const Idx: TTkValue);
    procedure SelectTo(const Idx: TTkValue);
  end;

  TFrame = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TLabel = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TListbox = class(TXYViewWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Activate(const Idx: TTkValue);
    function BBox(const Idx: TTkValue): TIntArray;
    function CurSelection: TIntArray;
    procedure Delete(const First: TTkValue);
    procedure Delete(const First, Last: TTkValue);
    function Get(const Idx: TTkValue): string;
    function Get(const First, Last: TTkValue): TStringArray;
    { -1 for None }
    function Index(const Idx: TTkValue): Integer;
    procedure Insert(const Idx: TTkValue;
      const Elements: array of TTkValue);
    function Nearest(Y: Integer): Integer;
    procedure ScanMark(X, Y: Integer);
    procedure ScanDragTo(X, Y: Integer);
    procedure See(const Idx: TTkValue);
    procedure SelectionAnchor(const Idx: TTkValue);
    procedure SelectionClear(const First: TTkValue); overload;
    procedure SelectionClear(const First, Last: TTkValue); overload;
    function SelectionIncludes(const Idx: TTkValue): Boolean;
    procedure SelectionSet(const First: TTkValue);
    procedure SelectionSet(const First, Last: TTkValue);
    function Size: Integer;
    function ItemCGet(const Idx: TTkValue; const Option: string): TTkValue;
    function ItemConfigure(const Idx: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
  end;

  TMenu = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure TkPopup(X, Y: Integer);
    procedure TkPopup(X, Y: Integer; const Entry: TTkValue);
    procedure Activate(const Idx: TTkValue);
    procedure Add(const ItemKind: string; const Pairs: array of TTkValue);
    procedure AddCascade(const Pairs: array of TTkValue);
    procedure AddCheckbutton(const Pairs: array of TTkValue);
    procedure AddCommand(const Pairs: array of TTkValue);
    procedure AddRadiobutton(const Pairs: array of TTkValue);
    procedure AddSeparator;
    procedure AddSeparator(const Pairs: array of TTkValue);
    procedure Insert(const Idx: TTkValue; const ItemKind: string;
      const Pairs: array of TTkValue);
    procedure InsertCascade(const Idx: TTkValue;
      const Pairs: array of TTkValue);
    procedure InsertCheckbutton(const Idx: TTkValue;
      const Pairs: array of TTkValue);
    procedure InsertCommand(const Idx: TTkValue;
      const Pairs: array of TTkValue);
    procedure InsertRadiobutton(const Idx: TTkValue;
      const Pairs: array of TTkValue);
    procedure InsertSeparator(const Idx: TTkValue);
    procedure Delete(const Idx: TTkValue);
    procedure Delete(const Index1, Index2: TTkValue);
    function EntryCGet(const Idx: TTkValue;
      const Option: string): TTkValue;
    function EntryConfigure(const Idx: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    procedure EntryConfig(const Idx: TTkValue;
      const Pairs: array of TTkValue);
    { -1 for None }
    function Index(const Idx: TTkValue): Integer;
    function Invoke(const Idx: TTkValue): TTkValue;
    procedure Post(X, Y: Integer);
    function ItemType(const Idx: TTkValue): string;
    procedure Unpost;
    function XPosition(const Idx: TTkValue): Integer;
    function YPosition(const Idx: TTkValue): Integer;
  end;

  TMenubutton = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TMessage = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TRadiobutton = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Deselect;
    procedure Flash;
    function Invoke: TTkValue;
    procedure Select;
  end;

  TScale = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    { an int or a float }
    function Get: TTkValue;
    procedure SetValue(const Value: TTkValue);
    function Coords: TIntArray;
    function Coords(const Value: TTkValue): TIntArray;
    function Identify(X, Y: Integer): string;
  end;

  TScrollbar = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Activate: string;
    procedure Activate(const Element: string);
    function Delta(DeltaX, DeltaY: Integer): Double;
    function Fraction(X, Y: Integer): Double;
    function Identify(X, Y: Integer): string;
    function Get: TDoubleArray;
    procedure SetValue(const First, Last: TTkValue);
    { for the xscrollcommand and yscrollcommand of a widget:
      @Bar.SetArgs }
    procedure SetArgs(const Args: array of TTkValue);
  end;

  TTextDump = record
    Key, Value, Index: string;
  end;
  TTextDumpArray = array of TTextDump;

  TText = class(TXYViewWidget)
  private
    FDump: TTextDumpArray;
    procedure DumpTriple(const Args: array of TTkValue);
    function OptionName(const Option: string): string;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function BBox(const Idx: TTkValue): TIntArray;
    function Compare(const Index1: TTkValue; const Op: string;
      const Index2: TTkValue): Boolean;
    { Kinds: 'chars', 'lines', 'ypixels', 'update' ... As in Python 3.12 the
      result is tvNone for 0, a tuple of one for one kind, or a tuple. }
    function Count(const Index1, Index2: TTkValue;
      const Kinds: array of string): TTkValue;
    function Debug: Boolean;
    procedure Debug(Flag: Boolean);
    procedure Delete(const Index1: TTkValue);
    procedure Delete(const Index1, Index2: TTkValue);
    function DLineInfo(const Idx: TTkValue): TIntArray;
    { Kinds: 'all', 'image', 'mark', 'tag', 'text', 'window' }
    function Dump(const Index1, Index2: TTkValue;
      const Kinds: array of string): TTextDumpArray;
    procedure DumpTo(const Index1, Index2, Command: TTkValue;
      const Kinds: array of string);
    function Edit(const Args: array of TTkValue): TTkValue;
    function EditModified: Boolean;
    procedure EditModified(Flag: Boolean);
    procedure EditRedo;
    procedure EditReset;
    procedure EditSeparator;
    procedure EditUndo;
    function Get(const Index1: TTkValue): string;
    function Get(const Index1, Index2: TTkValue): string;
    function ImageCGet(const Idx: TTkValue;
      const Option: string): TTkValue;
    function ImageConfigure(const Idx: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    function ImageCreate(const Idx: TTkValue;
      const Pairs: array of TTkValue): string;
    function EmbeddedImageNames: TTkValue;
    function Index(const Idx: TTkValue): string;
    procedure Insert(const Idx: TTkValue; const Chars: string);
    { Tags: a tag or a tuple of tags, then more text and tags }
    procedure Insert(const Idx: TTkValue; const Chars: string;
      const Tags: array of TTkValue);
    function MarkGravity(const MarkName: string): string;
    procedure MarkGravity(const MarkName, Direction: string);
    function MarkNames: TStringArray;
    procedure MarkSet(const MarkName: string; const Idx: TTkValue);
    procedure MarkUnset(const Names: array of TTkValue);
    { '' for None }
    function MarkNext(const Idx: TTkValue): string;
    function MarkPrevious(const Idx: TTkValue): string;
    procedure PeerCreate(const NewPathName: string;
      const Pairs: array of TTkValue);
    function PeerNames: TStringArray;
    procedure Replace(const Index1, Index2: TTkValue; const Chars: string);
    procedure Replace(const Index1, Index2: TTkValue; const Chars: string;
      const Tags: array of TTkValue);
    procedure ScanMark(X, Y: Integer);
    procedure ScanDragTo(X, Y: Integer);
    { Flags: 'forwards', 'backwards', 'exact', 'regexp', 'nocase', 'elide'.
      '' if it is not found. }
    function Search(const Pattern: string; const Idx: TTkValue): string;
    function Search(const Pattern: string; const Idx, StopIndex: TTkValue;
      const Flags: array of string; Count_: TVariable = nil): string;
    procedure See(const Idx: TTkValue);
    procedure TagAdd(const TagName: string; const Index1: TTkValue);
    procedure TagAdd(const TagName: string; const Index1, Index2: TTkValue);
    { More: more pairs of indices }
    procedure TagAdd(const TagName: string; const Index1, Index2: TTkValue;
      const More: array of TTkValue);
    procedure TagUnbind(const TagName, Sequence: string;
      const FuncId: string = '');
    function TagBind(const TagName, Sequence: string; const Func: TTkValue;
      Add: Boolean = False): string;
    function TagCGet(const TagName, Option: string): TTkValue;
    function TagConfigure(const TagName: string;
      const Pairs: array of TTkValue): TTkValue;
    procedure TagConfig(const TagName: string;
      const Pairs: array of TTkValue);
    procedure TagDelete(const Names: array of TTkValue);
    procedure TagLower(const TagName: string);
    procedure TagLower(const TagName, BelowThis: string);
    function TagNames: TStringArray;
    function TagNames(const Idx: TTkValue): TStringArray;
    { two indices, or empty }
    function TagNextRange(const TagName: string;
      const Index1: TTkValue): TStringArray;
    function TagNextRange(const TagName: string;
      const Index1, Index2: TTkValue): TStringArray;
    function TagPrevRange(const TagName: string;
      const Index1: TTkValue): TStringArray;
    function TagPrevRange(const TagName: string;
      const Index1, Index2: TTkValue): TStringArray;
    procedure TagRaise(const TagName: string);
    procedure TagRaise(const TagName, AboveThis: string);
    function TagRanges(const TagName: string): TStringArray;
    procedure TagRemove(const TagName: string; const Index1: TTkValue);
    procedure TagRemove(const TagName: string;
      const Index1, Index2: TTkValue);
    function WindowCGet(const Idx: TTkValue;
      const Option: string): TTkValue;
    function WindowConfigure(const Idx: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    procedure WindowCreate(const Idx: TTkValue;
      const Pairs: array of TTkValue);
    function WindowNames: TStringArray;
    procedure YViewPickPlace(const What: array of TTkValue);
  end;

  { tkinter.OptionMenu: a button with a menu of values }
  TOptionMenu = class(TMenubutton)
  private
    FMenu: TMenu;
    FMenuName: string;
  public
    { Command gets the chosen value; TkNone for no command }
    constructor Create(AMaster: TMisc; Variable: TVariable;
      const Value: TTkValue; const Values: array of TTkValue);
    constructor Create(AMaster: TMisc; Variable: TVariable;
      const Value: TTkValue; const Values: array of TTkValue;
      const Command: TTkValue);
    procedure DestroyWidget; override;
    property Menu: TMenu read FMenu;
    property MenuName: string read FMenuName;
  end;

  TSpinbox = class(TXViewWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function BBox(const Idx: TTkValue): TIntArray;
    procedure Delete(const First: TTkValue);
    procedure Delete(const First, Last: TTkValue);
    function Get: string;
    procedure ICursor(const Idx: TTkValue);
    function Identify(X, Y: Integer): string;
    function Index(const Idx: TTkValue): Integer;
    procedure Insert(const Idx: TTkValue; const S: string);
    { 'buttonup' or 'buttondown' }
    procedure Invoke(const Element: string);
    function Scan(const Args: array of TTkValue): TIntArray;
    procedure ScanMark(X: Integer);
    procedure ScanDragTo(X: Integer);
    function Selection(const Args: array of TTkValue): TIntArray;
    procedure SelectionAdjust(const Idx: TTkValue);
    procedure SelectionClear; override;
    function SelectionElement: string;
    procedure SelectionElement(const Element: string);
    procedure SelectionFrom(const Idx: TTkValue);
    function SelectionPresent: Boolean;
    procedure SelectionRange(const First, Last: TTkValue);
    procedure SelectionTo(const Idx: TTkValue);
  end;

  TLabelFrame = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TPanedWindow = class(TWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Add(Child: TMisc);
    procedure Add(Child: TMisc; const Pairs: array of TTkValue);
    procedure Remove(const Child: TTkValue);
    procedure Forget(const Child: TTkValue);
    function Identify(X, Y: Integer): TTkValue;
    function Proxy(const Args: array of TTkValue): TIntArray;
    function ProxyCoord: TIntArray;
    procedure ProxyForget;
    procedure ProxyPlace(X, Y: Integer);
    function Sash(const Args: array of TTkValue): TIntArray;
    function SashCoord(Idx: Integer): TIntArray;
    procedure SashMark(Idx: Integer);
    procedure SashPlace(Idx, X, Y: Integer);
    function PaneCGet(Child: TMisc; const Option: string): TTkValue;
    function PaneConfigure(const Child: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    function Panes: TStringArray;
  end;

  { tkinter.Image }
  TImage = class(TTkObject)
  protected
    FTk: TTkApp;
    FName: string;
    procedure Build(const ImgType, AName: string; AMaster: TMisc;
      const Pairs: array of TTkValue);
  private
    function GetItem(const Key: string): TTkValue; virtual;
    procedure SetItem(const Key: string; const Value: TTkValue);
  public
    constructor Create(const ImgType, AName: string; AMaster: TMisc;
      const Pairs: array of TTkValue);
    destructor Destroy; override;
    function TclName: string; override;
    procedure Configure(const Pairs: array of TTkValue);
    function Height: Integer;
    function Width: Integer;
    function ImageType: string;
    property Items[const Key: string]: TTkValue read GetItem
      write SetItem; default;
    property Tk: TTkApp read FTk;
  end;

  { tkinter.PhotoImage: PNG, GIF, PPM and PGM files, or data }
  TPhotoImage = class(TImage)
  private
    function GetItem(const Key: string): TTkValue; override;
  public
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue;
      const AName: string = '');
    procedure Blank;
    function CGet(const Option: string): TTkValue;
    { new images, with the same owner }
    function Copy: TPhotoImage;
    function Zoom(X: Integer; Y: Integer = 0): TPhotoImage;
    function Subsample(X: Integer; Y: Integer = 0): TPhotoImage;
    { red, green, blue }
    function Get(X, Y: Integer): TIntArray;
    { Data: a tuple of rows, each a tuple of colours }
    procedure Put(const Data: TTkValue);
    procedure Put(const Data: TTkValue; const ToCoords: array of Integer);
    procedure WriteFile(const FileName: string; const Format: string = '');
    procedure WriteFile(const FileName, Format: string;
      const FromCoords: array of Integer);
    function TransparencyGet(X, Y: Integer): Boolean;
    procedure TransparencySet(X, Y: Integer; Flag: Boolean);
  end;

  { tkinter.BitmapImage: X11 bitmaps }
  TBitmapImage = class(TImage)
  public
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue;
      const AName: string = '');
  end;

{ ---- Values ---- }

function TkNone: TTkValue;
{ callables; nil is None }
operator :=(A: TTkCommandMethod): TTkValue;
operator :=(A: TTkArgsMethod): TTkValue;
operator :=(A: TTkFuncMethod): TTkValue;
operator :=(A: TTkEventMethod): TTkValue;
operator :=(A: TTkCommandProc): TTkValue;
operator :=(A: TTkArgsProc): TTkValue;
operator :=(A: TTkFuncProc): TTkValue;
operator :=(A: TTkEventProc): TTkValue;
{ a tuple; also a list }
function TkTuple(const Items: array of TTkValue): TTkValue;
{ a dict, of pairs }
function TkDict(const Pairs: array of TTkValue): TTkValue;
function TkBytes(const Data: string): TTkValue;
{ functools.partial(Func, *Args): what lambda is mostly used for }
function TkPartial(const Func: TTkValue;
  const Args: array of TTkValue): TTkValue;
function TkArray(const Items: array of TTkValue): TTkValueArray;
function TkConcat(const A, B: array of TTkValue): TTkValueArray;

{ ---- Functions of the module ---- }

{ _join, _stringify, _flatten, _cnfmerge, _splitdict }
function TkJoin(const Value: TTkValue): string;
function TkStringify(const Value: TTkValue): string;
function TkFlatten(const Value: TTkValue): TTkValue;
function TkCnfMerge(const Pairs: array of TTkValue): TTkValue;
function TkSplitDict(Tk: TTkApp; const V: TTkValue;
  CutMinus: Boolean = True): TTkValue;
function ParsePatchLevel(const Version: string): TPatchLevel;

procedure NoDefaultRoot;
{ _get_default_root }
function GetDefaultRoot(const What: string = ''): TTk;
{ _get_temp_root, _destroy_temp_root }
function GetTempRoot: TTk;
procedure DestroyTempRoot(Master: TMisc);
{ tkinter.mainloop }
procedure MainLoop(N: Integer = 0);
{ tkinter.Tcl: an interpreter without Tk }
function Tcl(const ScreenName: string = ''; const BaseName: string = '';
  const AClassName: string = 'Tk'; UseTk: Boolean = False): TTk;
function ImageNames: TStringArray;
function ImageTypes: TStringArray;
{ EventHook of _tkinter: handles events until there is something to read on
  the standard input. An exception of a handler is written to the standard
  error. }
procedure TkEventHook;
{ input(): a line of the standard input, while the windows stay alive.
  EPyEOFError at the end of the input }
function TkInput(const Prompt: string = ''): string;

type
  TTkProfileHook = procedure(ARoot: TTk; const AFileName: string);

var
  { gets the files .Tk.py and .NAME.py that readprofile finds in the home
    directory, which Python runs }
  TkProfileHook: TTkProfileHook = nil;

  { tkinter._debug: a TTk that is made while it is True prints the Tcl
    commands to the standard error }
  TkDebug: Boolean = False;

{ sys.getbusywaitinterval's namesakes in _tkinter are left out: every Tcl
  of today is threaded and waits for events. }

implementation

uses
  StrUtils, Json, Csv, StringX;

const
  AllMasked: TFPUExceptionMask = [exInvalidOp, exDenormalized, exZeroDivide,
    exOverflow, exUnderflow, exPrecision];

type
  { how a callback takes its arguments }
  TCallForm = (cfCommand, cfArgs, cfFunc, cfEvent);

  TCallback = class(TInterfacedObject, ITkCallback)
  private
    FForm: TCallForm;
    { a method, or the address of a routine in Code with IsProc }
    FMethod: TMethod;
    FIsProc: Boolean;
  public
    constructor Create(AForm: TCallForm; const AMethod: TMethod);
    constructor CreateProc(AForm: TCallForm; Code: Pointer);
    function WantsEvent: Boolean;
    function Invoke(const Args: TTkValueArray): TTkValue;
    procedure InvokeEvent(Event: TTkEvent);
  end;

  { functools.partial }
  TPartial = class(TInterfacedObject, ITkCallback)
  private
    FFunc: ITkCallback;
    FArgs: TTkValueArray;
  public
    constructor Create(const AFunc: ITkCallback; const AArgs: TTkValueArray);
    function WantsEvent: Boolean;
    function Invoke(const Args: TTkValueArray): TTkValue;
    procedure InvokeEvent(Event: TTkEvent);
  end;

  { tkinter.CallWrapper }
  TCallWrapper = class(TInterfacedObject, ITkCallback)
  private
    FFunc: ITkCallback;
    FSubst: Boolean;
    FRoot: TTk;
  public
    constructor Create(const AFunc: ITkCallback; ASubst: Boolean;
      ARoot: TTk);
    function WantsEvent: Boolean;
    function Invoke(const Args: TTkValueArray): TTkValue;
    procedure InvokeEvent(Event: TTkEvent);
  end;

  { callit() of Misc.after }
  TAfterCall = class(TInterfacedObject, ITkCallback)
  private
    FFunc: ITkCallback;
    FArgs: TTkValueArray;
    FWidget: TMisc;
    FName: string;
  public
    function WantsEvent: Boolean;
    function Invoke(const Args: TTkValueArray): TTkValue;
    procedure InvokeEvent(Event: TTkEvent);
  end;

  { tkinter._setit }
  TSetIt = class(TInterfacedObject, ITkCallback)
  private
    FVar: TVariable;
    FValue: TTkValue;
    FCallback: ITkCallback;
  public
    function WantsEvent: Boolean;
    function Invoke(const Args: TTkValueArray): TTkValue;
    procedure InvokeEvent(Event: TTkEvent);
  end;

  { the commands tkerror and exit }
  TTkErrorCall = class(TInterfacedObject, ITkCallback)
  private
    FIsExit: Boolean;
  public
    constructor Create(AIsExit: Boolean);
    function WantsEvent: Boolean;
    function Invoke(const Args: TTkValueArray): TTkValue;
    procedure InvokeEvent(Event: TTkEvent);
  end;

  TTclObjRef = class(TInterfacedObject, ITclObj)
  private
    FObj: PTclObj;
  public
    constructor Create(AObj: PTclObj);
    destructor Destroy; override;
    function Obj: PTclObj;
    function TypeName: string;
    function Text: string;
  end;

  { PythonCmd_ClientData }
  TCommandData = class
    App: TTkApp;
    Func: ITkCallback;
  end;

  TFileData = class
    Func: ITkCallback;
    Fd: Integer;
  end;

  TJobKind = (jkCall, jkGetVar, jkSetVar, jkUnsetVar, jkCreateCommand,
    jkDeleteCommand);

  { something that the thread of the interpreter does for another thread }
  TJob = class
    App: TTkApp;
    Kind: TJobKind;
    Args: TTkValueArray;
    Name1, Name2: string;
    Flags: Integer;
    Value, Res: TTkValue;
    Func: ITkCallback;
    Error: TObject;
    Done: PRTLEvent;
    procedure Execute;
  end;

  { what a Tcl_ObjType is converted to }
  TTclTypeKind = (ttString, ttBoolean, ttByteArray, ttDouble, ttInt,
    ttBignum, ttList, ttOther);

var
  { errorInCmd, excInCmd, quitMainLoop }
  ErrorInCmd: Boolean = False;
  ExcInCmd: TObject = nil;
  QuitMainLoop: Boolean = False;
  SupportDefaultRoot: Boolean = True;
  DefaultRoot: TTk = nil;
  VarNum: Integer = 0;
  CallbackNum: Int64 = 100000000;
  CheckbuttonCount: Integer = 0;
  LastImageId: Integer = 0;
  FileDatas: TFPList = nil;
  TypeCache: array of record
    P: PTclObjType;
    Kind: TTclTypeKind;
  end;

threadvar
  { the mask of the Pascal code that called Tcl }
  PascalMask: TFPUExceptionMask;

function EnterTcl: TFPUExceptionMask;
begin
  { C code expects that floating point errors raise nothing }
  Result := SetExceptionMask(AllMasked);
  PascalMask := Result;
end;

procedure LeaveTcl(Saved: TFPUExceptionMask);
begin
  SetExceptionMask(Saved);
end;

{ The start and the end of Pascal code that Tcl calls. }
procedure EnterPascal(out Saved: TFPUExceptionMask);
begin
  { what was set before Tcl was called }
  Saved := PascalMask;
  SetExceptionMask(Saved);
end;

procedure LeavePascal(Saved: TFPUExceptionMask);
begin
  { a call of Tcl in between may have changed it }
  PascalMask := Saved;
  SetExceptionMask(AllMasked);
end;

{ ---- Exceptions ---- }

function ETkExit.PyName: string;
begin
  Result := 'SystemExit';
end;

function ETclError.PyName: string;
begin
  Result := '_tkinter.TclError';
end;

{ ---- Strings: unicodeFromTclStringAndSize ---- }

function FromTclString(P: PAnsiChar; Len: NativeInt): string;
var
  I, J: Integer;
  Ch: LongWord;

  function Between(At: Integer; Low, High: Byte): Boolean;
  begin
    { is the byte at this place, counted from 1, in the range }
    Result := (At <= Len) and (Byte(P[At - 1]) >= Low) and
      (Byte(P[At - 1]) <= High);
  end;

begin
  SetString(Result, P, Len);
  { most texts need no change }
  if (Pos(#$C0, Result) = 0) and (Pos(#$ED, Result) = 0) then
    Exit;
  I := 1;
  J := 0;
  while I <= Len do
  begin
    Inc(J);
    if Between(I, $C0, $C0) and Between(I + 1, $80, $80) then
    begin
      { Tcl's null character }
      Result[J] := #0;
      Inc(I, 2);
    end
    else if Between(I, $ED, $ED) and Between(I + 1, $A0, $AF) and
      Between(I + 2, $80, $BF) and Between(I + 3, $ED, $ED) and
      Between(I + 4, $B0, $BF) and Between(I + 5, $80, $BF) then
    begin
      { a pair of surrogates, as in CESU-8 }
      Ch := $10000 +
        (((LongWord(Byte(P[I]) and $0F) shl 6) or
        (Byte(P[I + 1]) and $3F)) shl 10) +
        ((LongWord(Byte(P[I + 3]) and $0F) shl 6) or
        (Byte(P[I + 4]) and $3F));
      { the same character in four bytes }
      Result[J] := Chr($F0 or (Ch shr 18));
      Result[J + 1] := Chr($80 or ((Ch shr 12) and $3F));
      Result[J + 2] := Chr($80 or ((Ch shr 6) and $3F));
      Result[J + 3] := Chr($80 or (Ch and $3F));
      Inc(J, 3);
      Inc(I, 6);
    end
    else
    begin
      Result[J] := P[I - 1];
      Inc(I);
    end;
  end;
  SetLength(Result, J);
end;

function ObjText(Obj: PTclObj): string;
var
  Len: NativeInt;
  P: PAnsiChar;
begin
  Len := 0;
  P := Tcl_GetStringFromObj(Obj, @Len);
  Result := FromTclString(P, Len);
end;

procedure IncrRef(Obj: PTclObj);
begin
  Tcl_DbIncrRefCount(Obj, 'Tkinter', 0);
end;

procedure DecrRef(Obj: PTclObj);
begin
  Tcl_DbDecrRefCount(Obj, 'Tkinter', 0);
end;

{ ---- TTclObjRef ---- }

constructor TTclObjRef.Create(AObj: PTclObj);
begin
  inherited Create;
  FObj := AObj;
  IncrRef(FObj);
end;

destructor TTclObjRef.Destroy;
begin
  if FObj <> nil then
    DecrRef(FObj);
  inherited Destroy;
end;

function TTclObjRef.Obj: PTclObj;
begin
  Result := FObj;
end;

function TTclObjRef.TypeName: string;
begin
  { a plain text has no type }
  if FObj^.TypePtr = nil then
    Result := ''
  else
    Result := FObj^.TypePtr^.Name;
end;

function TTclObjRef.Text: string;
begin
  Result := ObjText(FObj);
end;

{ ---- TTkObject ---- }

procedure TTkObject.SetOwner(AOwner: TMisc);
begin
  FOwner := AOwner;
  if AOwner <> nil then
    AOwner.FOwned.Add(Self);
end;

destructor TTkObject.Destroy;
begin
  if FOwner <> nil then
    { the owner must not free it again }
    FOwner.FOwned.Extract(Self);
  inherited Destroy;
end;

{ ---- Callbacks ---- }

procedure WrongForm;
begin
  raise EPyTypeError.Create('the handler takes an event, but it is not ' +
    'called for one');
end;

constructor TCallback.Create(AForm: TCallForm; const AMethod: TMethod);
begin
  inherited Create;
  FForm := AForm;
  FMethod := AMethod;
end;

constructor TCallback.CreateProc(AForm: TCallForm; Code: Pointer);
begin
  inherited Create;
  FForm := AForm;
  FMethod.Code := Code;
  FIsProc := True;
end;

function TCallback.WantsEvent: Boolean;
begin
  Result := FForm = cfEvent;
end;

{ a call by the kind of the handler; only a function has a result }
function TCallback.Invoke(const Args: TTkValueArray): TTkValue;
var
  CommandMethod: TTkCommandMethod;
  ArgsMethod: TTkArgsMethod;
  FuncMethod: TTkFuncMethod;
  CommandProc: TTkCommandProc;
  ArgsProc: TTkArgsProc;
  FuncProc: TTkFuncProc;
begin
  Result := TkNone;
  case FForm of
    cfCommand:
      if FIsProc then
      begin
        Pointer(CommandProc) := FMethod.Code;
        CommandProc();
      end
      else
      begin
        TMethod(CommandMethod) := FMethod;
        CommandMethod();
      end;
    cfArgs:
      if FIsProc then
      begin
        Pointer(ArgsProc) := FMethod.Code;
        ArgsProc(Args);
      end
      else
      begin
        TMethod(ArgsMethod) := FMethod;
        ArgsMethod(Args);
      end;
    cfFunc:
      if FIsProc then
      begin
        Pointer(FuncProc) := FMethod.Code;
        Result := FuncProc(Args);
      end
      else
      begin
        TMethod(FuncMethod) := FMethod;
        Result := FuncMethod(Args);
      end;
    cfEvent:
      WrongForm;
  end;
end;

procedure TCallback.InvokeEvent(Event: TTkEvent);
var
  EventMethod: TTkEventMethod;
  EventProc: TTkEventProc;
begin
  if FForm <> cfEvent then
    { a handler without event is simply called }
    Event.Result := Invoke(nil)
  else if FIsProc then
  begin
    Pointer(EventProc) := FMethod.Code;
    EventProc(Event);
  end
  else
  begin
    TMethod(EventMethod) := FMethod;
    EventMethod(Event);
  end;
end;

constructor TPartial.Create(const AFunc: ITkCallback;
  const AArgs: TTkValueArray);
begin
  inherited Create;
  FFunc := AFunc;
  FArgs := AArgs;
end;

function TPartial.WantsEvent: Boolean;
begin
  Result := FFunc.WantsEvent;
end;

function TPartial.Invoke(const Args: TTkValueArray): TTkValue;
begin
  { the stored arguments come first }
  Result := FFunc.Invoke(TkConcat(FArgs, Args));
end;

procedure TPartial.InvokeEvent(Event: TTkEvent);
begin
  if FFunc.WantsEvent then
    FFunc.InvokeEvent(Event)
  else
    { the event is dropped, as Func does not want it }
    Event.Result := FFunc.Invoke(FArgs);
end;

{ ---- TTkValue ---- }

function MakeValue(AKind: TTkKind): TTkValue;
begin
  { Default also clears the managed fields }
  Result := Default(TTkValue);
  Result.Kind := AKind;
end;

function MakeCallback(const Func: ITkCallback): TTkValue;
begin
  Result := MakeValue(tvCallback);
  Result.Intf := Func;
end;

function MethodValue(Form: TCallForm; const M: TMethod): TTkValue;
begin
  { nil means: no handler }
  if M.Code = nil then
    Result := MakeValue(tvNone)
  else
    Result := MakeCallback(TCallback.Create(Form, M));
end;

function ProcValue(Form: TCallForm; Code: Pointer): TTkValue;
begin
  if Code = nil then
    Result := MakeValue(tvNone)
  else
    Result := MakeCallback(TCallback.CreateProc(Form, Code));
end;

function TkNone: TTkValue;
begin
  Result := MakeValue(tvNone);
end;

function TkArray(const Items: array of TTkValue): TTkValueArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    Result[I] := Items[I];
end;

function TkConcat(const A, B: array of TTkValue): TTkValueArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) + Length(B));
  for I := 0 to High(A) do
    Result[I] := A[I];
  for I := 0 to High(B) do
    Result[Length(A) + I] := B[I];
end;

function TkTuple(const Items: array of TTkValue): TTkValue;
begin
  Result := MakeValue(tvTuple);
  Result.Items := TkArray(Items);
end;

function TkDict(const Pairs: array of TTkValue): TTkValue;
begin
  Result := TkCnfMerge(Pairs);
end;

function TkBytes(const Data: string): TTkValue;
begin
  Result := MakeValue(tvBytes);
  Result.S := Data;
end;

function TkPartial(const Func: TTkValue;
  const Args: array of TTkValue): TTkValue;
begin
  if Func.Kind <> tvCallback then
    raise EPyTypeError.Create('the first argument must be callable');
  Result := MakeCallback(TPartial.Create(Func.Intf as ITkCallback,
    TkArray(Args)));
end;

class operator TTkValue.:=(A: Int64): TTkValue;
begin
  Result := MakeValue(tvInt);
  Result.I := A;
end;

class operator TTkValue.:=(const A: string): TTkValue;
begin
  Result := MakeValue(tvStr);
  Result.S := A;
end;

class operator TTkValue.:=(A: Boolean): TTkValue;
begin
  Result := MakeValue(tvBool);
  Result.I := Ord(A);
end;

class operator TTkValue.:=(A: Double): TTkValue;
begin
  Result := MakeValue(tvFloat);
  Result.F := A;
end;

class operator TTkValue.:=(A: TTkObject): TTkValue;
begin
  if A = nil then
    Exit(MakeValue(tvNone));
  Result := MakeValue(tvObject);
  Result.O := A;
end;

class operator TTkValue.:=(const A: TStringArray): TTkValue;
var
  N: Integer;
begin
  Result := MakeValue(tvTuple);
  SetLength(Result.Items, Length(A));
  for N := 0 to High(A) do
    Result.Items[N] := A[N];
end;

operator :=(A: TTkCommandMethod): TTkValue;
begin
  { each kind of handler keeps its kind in the value }
  Result := MethodValue(cfCommand, TMethod(A));
end;

operator :=(A: TTkArgsMethod): TTkValue;
begin
  Result := MethodValue(cfArgs, TMethod(A));
end;

operator :=(A: TTkFuncMethod): TTkValue;
begin
  Result := MethodValue(cfFunc, TMethod(A));
end;

operator :=(A: TTkEventMethod): TTkValue;
begin
  Result := MethodValue(cfEvent, TMethod(A));
end;

operator :=(A: TTkCommandProc): TTkValue;
begin
  Result := ProcValue(cfCommand, Pointer(A));
end;

operator :=(A: TTkArgsProc): TTkValue;
begin
  Result := ProcValue(cfArgs, Pointer(A));
end;

operator :=(A: TTkFuncProc): TTkValue;
begin
  Result := ProcValue(cfFunc, Pointer(A));
end;

operator :=(A: TTkEventProc): TTkValue;
begin
  Result := ProcValue(cfEvent, Pointer(A));
end;

class operator TTkValue.:=(const A: TTkValue): string;
begin
  Result := A.AsStr;
end;

class operator TTkValue.:=(const A: TTkValue): Int64;
begin
  Result := A.AsInt;
end;

class operator TTkValue.:=(const A: TTkValue): LongInt;
begin
  Result := A.AsInt;
end;

class operator TTkValue.:=(const A: TTkValue): Double;
begin
  Result := A.AsFloat;
end;

class operator TTkValue.:=(const A: TTkValue): Boolean;
begin
  Result := A.AsBool;
end;

function TTkValue.IsNone: Boolean;
begin
  Result := Kind = tvNone;
end;

function TTkValue.Repr: string;
var
  N: Integer;
begin
  case Kind of
    tvNone:
      Result := 'None';
    tvStr:
      Result := StringX.PythonReprStr(S);
    tvBytes:
      Result := StringX.PythonReprBytes(S);
    tvTuple:
      begin
        Result := '';
        for N := 0 to High(Items) do
        begin
          if N > 0 then
            Result := Result + ', ';
          Result := Result + Items[N].Repr;
        end;
        { one item: ('a',) }
        if Length(Items) = 1 then
          Result := Result + ',';
        Result := '(' + Result + ')';
      end;
    tvDict:
      begin
        Result := '';
        for N := 0 to Count - 1 do
        begin
          if N > 0 then
            Result := Result + ', ';
          Result := Result + StringX.PythonReprStr(KeyAt(N)) + ': ' + ValueAt(N).Repr;
        end;
        Result := '{' + Result + '}';
      end;
    tvObj:
      Result := '<' + (Intf as ITclObj).TypeName + ' object: ' +
        StringX.PythonReprStr((Intf as ITclObj).Text) + '>';
  else
    Result := AsStr;
  end;
end;

function TTkValue.AsStr: string;
begin
  case Kind of
    tvBool:
      if I <> 0 then
        Result := 'True'
      { the conversions follow str(), int(), float() and bool() }
      else
        Result := 'False';
    tvInt:
      Result := IntToStr(I);
    tvFloat:
      Result := PythonFloatRepr(F);
    tvTuple, tvDict:
      { the text of the Tcl list; Python has the repr of the tuple }
      Result := TkJoin(Self);
    tvObj:
      Result := (Intf as ITclObj).Text;
    tvObject:
      Result := O.TclName;
    tvNone:
      Result := '';
    tvCallback:
      raise EPyTypeError.Create('a callable has no text');
  else
    Result := S;
  end;
end;

function TTkValue.AsInt: Int64;
var
  T: string;
  Code: Integer;
begin
  case Kind of
    tvBool, tvInt:
      Result := I;
    tvFloat:
      Result := Trunc(F);
    tvStr, tvObj, tvBigInt:
      begin
        T := Trim(AsStr);
        { Val also knows $ and other forms, so the first character is checked
          }
        Val(T, Result, Code);
        if (T = '') or (Code <> 0) or
          not (T[1] in ['0'..'9', '+', '-']) then
          raise EPyValueError.Create('invalid literal for int() with ' +
            'base 10: ''' + AsStr + '''');
      end;
  else
    raise EPyTypeError.Create('int() argument must be a string or a ' +
      'number');
  end;
end;

function TTkValue.AsFloat: Double;
var
  Code: Integer;
begin
  case Kind of
    tvBool, tvInt:
      Result := I;
    tvFloat:
      Result := F;
    tvStr, tvObj, tvBigInt:
      begin
        Val(Trim(AsStr), Result, Code);
        if Code <> 0 then
          raise EPyValueError.Create('could not convert string to float: ' +
            '''' + AsStr + '''');
      end;
  else
    raise EPyTypeError.Create('float() argument must be a string or a ' +
      'number');
  end;
end;

function TTkValue.AsBool: Boolean;
begin
  case Kind of
    tvNone:
      Result := False;
    tvBool, tvInt:
      Result := I <> 0;
    tvFloat:
      Result := F <> 0;
    tvStr, tvBytes:
      Result := S <> '';
    tvTuple, tvDict:
      { an empty list or dict is false }
      Result := Items <> nil;
  else
    { an object is true, a Tcl_Obj too }
    Result := True;
  end;
end;

function TTkValue.Count: Integer;
begin
  { a dict holds keys and values in turns }
  Result := Length(Items);
  if Kind = tvDict then
    Result := Result div 2;
end;

function TTkValue.KeyAt(Index: Integer): string;
begin
  Result := Items[2 * Index].S;
end;

function TTkValue.ValueAt(Index: Integer): TTkValue;
begin
  Result := Items[2 * Index + 1];
end;

function FindKey(const D: TTkValue; const Key: string): Integer;
{ the number of the key in Items, or -1 }
begin
  Result := 0;
  while Result < Length(D.Items) do
  begin
    if D.Items[Result].S = Key then
      Exit;
    Inc(Result, 2);
  end;
  Result := -1;
end;

function TTkValue.HasKey(const Key: string): Boolean;
begin
  Result := FindKey(Self, Key) >= 0;
end;

procedure TTkValue.Put(const Key: string; const Value: TTkValue);
var
  Place: Integer;
  Copied: TTkValue;
begin
  { Value may be a part of this dict itself }
  Copied := Value;
  Place := FindKey(Self, Key);
  if Place < 0 then
  begin
    Place := Length(Items);
    SetLength(Items, Place + 2);
    Items[Place] := Key;
  end;
  Items[Place + 1] := Copied;
end;

procedure TTkValue.Remove(const Key: string);
var
  Place: Integer;
begin
  Place := FindKey(Self, Key);
  if Place >= 0 then
    { the key and its value }
    System.Delete(Items, Place, 2);
end;

function TTkValue.GetAt(const Index: TTkValue): TTkValue;
var
  Place: Int64;
begin
  if Kind = tvDict then
  begin
    { by the key }
    Place := FindKey(Self, Index.AsStr);
    if Place < 0 then
      raise EPyKeyError.Create('''' + Index.AsStr + '''');
    Exit(Items[Place + 1]);
  end;
  if Kind <> tvTuple then
    raise EPyTypeError.Create('only a tuple or a dict has items');
  { by the number; a negative one counts from the end }
  Place := Index.AsInt;
  if Place < 0 then
    Place := Place + Length(Items);
  if (Place < 0) or (Place > High(Items)) then
    raise EPyIndexError.Create('tuple index out of range');
  Result := Items[Place];
end;

{ ---- _join, _stringify, _flatten, _cnfmerge, _splitdict ---- }

function TkJoin(const Value: TTkValue): string;
var
  N: Integer;
begin
  Result := '';
  for N := 0 to High(Value.Items) do
  begin
    if N > 0 then
      { the words of a Tcl list }
      Result := Result + ' ';
    Result := Result + TkStringify(Value.Items[N]);
  end;
end;

function TkStringify(const Value: TTkValue): string;
const
  MAGIC = ['\', '{', '}'];
  SPACES = [#9..#13, ' '];
var
  C: Char;
  HasMagic, HasSpace: Boolean;
  T: string;
begin
  { a list inside a list }
  if Value.Kind = tvTuple then
  begin
    if Length(Value.Items) = 1 then
    begin
      Result := TkStringify(Value.Items[0]);
      for C in Result do
        { a word with these characters is not safe without braces }
        if C in MAGIC then
          Exit('{' + Result + '}');
    end
    else
      Result := '{' + TkJoin(Value) + '}';
    Exit;
  end;
  if Value.IsNone then
    Exit('None');
  T := Value.AsStr;
  { an empty word must be visible }
  if T = '' then
    Exit('{}');
  HasMagic := False;
  HasSpace := False;
  { which way of quoting is needed }
  for C in T do
    if C in MAGIC then
      HasMagic := True
    else if C in SPACES then
      HasSpace := True;
  if HasMagic then
  begin
    { a backslash before each special character }
    Result := '';
    for C in T do
      if C = #10 then
        Result := Result + '\n'
      else if (C in MAGIC) or (C in SPACES) then
        Result := Result + '\' + C
      else
        Result := Result + C;
    { a quote at the start would begin a quoted word }
    if Result[1] = '"' then
      Result := '\' + Result;
  end
  { braces are enough }
  else if (T[1] = '"') or HasSpace then
    Result := '{' + T + '}'
  else
    Result := T;
end;

procedure FlattenInto(var Res: TTkValueArray; const Value: TTkValue);
var
  N: Integer;
begin
  if Value.Kind = tvTuple then
    { lists inside lists become one list; None is left out }
    for N := 0 to High(Value.Items) do
      FlattenInto(Res, Value.Items[N])
  else if not Value.IsNone then
  begin
    SetLength(Res, Length(Res) + 1);
    Res[High(Res)] := Value;
  end;
end;

function TkFlatten(const Value: TTkValue): TTkValue;
var
  Res: TTkValueArray;
begin
  Res := nil;
  FlattenInto(Res, Value);
  Result := MakeValue(tvTuple);
  Result.Items := Res;
end;

function TkCnfMerge(const Pairs: array of TTkValue): TTkValue;
var
  N, M: Integer;
begin
  Result := MakeValue(tvDict);
  N := 0;
  while N <= High(Pairs) do
  begin
    { a whole dict with options }
    if Pairs[N].Kind = tvDict then
    begin
      for M := 0 to Pairs[N].Count - 1 do
        Result.Put(Pairs[N].KeyAt(M), Pairs[N].ValueAt(M));
      Inc(N);
      Continue;
    end;
    { None instead of a dict is allowed }
    if Pairs[N].Kind = tvNone then
    begin
      Inc(N);
      Continue;
    end;
    { a name and its value }
    if Pairs[N].Kind <> tvStr then
      raise EPyTypeError.Create('the name of an option must be a string');
    if N = High(Pairs) then
      raise EPyTypeError.Create('the option ''' + Pairs[N].S +
        ''' has no value');
    { a later value replaces an earlier one }
    Result.Put(Pairs[N].S, Pairs[N + 1]);
    Inc(N, 2);
  end;
end;

function TkSplitDict(Tk: TTkApp; const V: TTkValue;
  CutMinus: Boolean): TTkValue;
var
  T: TTkValue;
  N: Integer;
  Key: string;
begin
  { names and values in turns }
  T := Tk.SplitList(V);
  if Odd(Length(T.Items)) then
    raise EPyRuntimeError.Create('Tcl list representing a dict is ' +
      'expected to contain an even number of elements');
  Result := MakeValue(tvDict);
  for N := 0 to Length(T.Items) div 2 - 1 do
  begin
    Key := T.Items[2 * N].AsStr;
    { option names without the minus sign }
    if CutMinus and (Key[1] = '-') then
      System.Delete(Key, 1, 1);
    Result.Put(Key, T.Items[2 * N + 1]);
  end;
end;

{ ---- TTkApp: conversion ---- }

function TypeKind(P: PTclObjType): TTclTypeKind;
var
  N: Integer;
  Name: string;
begin
  { the name of the type is compared only once for each type }
  for N := 0 to High(TypeCache) do
    if TypeCache[N].P = P then
      Exit(TypeCache[N].Kind);
  Name := P^.Name;
  if (Name = 'boolean') or (Name = 'booleanString') then
    Result := ttBoolean
  else if Name = 'bytearray' then
    Result := ttByteArray
  else if Name = 'double' then
    Result := ttDouble
  else if (Name = 'int') or (Name = 'wideInt') then
    Result := ttInt
  else if Name = 'bignum' then
    Result := ttBignum
  else if Name = 'list' then
    Result := ttList
  else if Name = 'string' then
    Result := ttString
  else
    Result := ttOther;
  { the types stay as long as the library is loaded }
  SetLength(TypeCache, Length(TypeCache) + 1);
  TypeCache[High(TypeCache)].P := P;
  TypeCache[High(TypeCache)].Kind := Result;
end;

function TTkApp.FromObj(Value: PTclObj): TTkValue;
var
  Flag: LongInt;
  Len: NativeInt;
  P: Pointer;
  Wide: Int64;
  D: Double;
  Objv: PPTclObj;
  N: Integer;
begin
  Len := 0;
  { a value with a type becomes the fitting Pascal value }
  if Value^.TypePtr <> nil then
    case TypeKind(Value^.TypePtr) of
      ttBoolean:
        begin
          if Tcl_GetBooleanFromObj(FInterp, Value, @Flag) = TCL_ERROR then
            RaiseTclError;
          Exit(Flag <> 0);
        end;
      ttByteArray:
        begin
          P := Tcl_GetByteArrayFromObj(Value, @Len);
          Result := MakeValue(tvBytes);
          SetString(Result.S, PAnsiChar(P), Len);
          Exit;
        end;
      ttDouble:
        begin
          if Tcl_GetDoubleFromObj(FInterp, Value, @D) = TCL_ERROR then
            RaiseTclError;
          Exit(D);
        end;
      ttInt:
        begin
          if Tcl_GetWideIntFromObj(FInterp, Value, @Wide) = TCL_OK then
            Exit(Wide);
          { too large for Int64: keep the digits }
          Tcl_ResetResult(FInterp);
          Result := MakeValue(tvBigInt);
          Result.S := ObjText(Value);
          Exit;
        end;
      ttBignum:
        begin
          Result := MakeValue(tvBigInt);
          Result.S := ObjText(Value);
          Exit;
        end;
      ttList:
        begin
          if Tcl_ListObjGetElements(FInterp, Value, @Len, @Objv) =
            TCL_ERROR then
            RaiseTclError;
          Result := MakeValue(tvTuple);
          SetLength(Result.Items, Len);
          for N := 0 to Len - 1 do
            Result.Items[N] := FromObj(Objv[N]);
          Exit;
        end;
      ttOther:
        begin
          { types that are not known stay Tcl objects }
          Result := MakeValue(tvObj);
          Result.Intf := TTclObjRef.Create(Value);
          Exit;
        end;
    end;
  { no type, or a text }
  Result := ObjText(Value);
end;

{ a Tcl_Obj of a text; Tcl writes a null character as two bytes }
function NewText(const S: string): PTclObj;
var
  T: string;
begin
  T := S;
  if Pos(#0, T) > 0 then
    T := StringReplace(T, #0, #$C0#$80, [rfReplaceAll]);
  Result := Tcl_NewStringObj(PAnsiChar(T), Length(T));
end;

{ the routines that take a C string }
procedure CheckText(const S: string);
begin
  if Pos(#0, S) > 0 then
    raise EPyValueError.Create('embedded null character');
end;

function TTkApp.AsObj(const V: TTkValue): PTclObj;
var
  Objv: array of PTclObj;
  N: Integer;
begin
  case V.Kind of
    tvBytes:
      Result := Tcl_NewByteArrayObj(PAnsiChar(V.S), Length(V.S));
    tvBool, tvInt:
      { the caller must take a reference, or give the object to Tcl }
      Result := Tcl_NewWideIntObj(V.I);
    tvFloat:
      Result := Tcl_NewDoubleObj(V.F);
    tvTuple, tvDict:
      begin
        Objv := nil;
        SetLength(Objv, Length(V.Items));
        for N := 0 to High(Objv) do
          Objv[N] := AsObj(V.Items[N]);
        Result := Tcl_NewListObj(Length(Objv), PPTclObj(Objv));
      end;
    tvObj:
      Result := (V.Intf as ITclObj).Obj;
    tvNone:
      { only inside a list; as an argument None ends the call }
      Result := Tcl_NewStringObj('None', 4);
  else
    Result := NewText(V.AsStr);
  end;
end;

function TTkApp.ObjectResult: TTkValue;
var
  Value: PTclObj;
begin
  Value := Tcl_GetObjResult(FInterp);
  if not FWantObjects then
    Exit(ObjText(Value));
  { something may replace the result while it is converted }
  IncrRef(Value);
  try
    Result := FromObj(Value);
  finally
    DecrRef(Value);
  end;
end;

procedure TTkApp.RaiseTclError;
begin
  { the message is in the result }
  raise ETclError.Create(ObjText(Tcl_GetObjResult(FInterp)));
end;

{ ---- TTkApp: calls from other threads ---- }

procedure TJob.Execute;
begin
  try
    case Kind of
      jkCall:
        Res := App.DoCall(Args);
      jkGetVar:
        Res := App.DoGetVar(Name1, Name2, Flags);
      jkSetVar:
        App.DoSetVar(Name1, Name2, Value, Flags);
      jkUnsetVar:
        App.DoUnsetVar(Name1, Name2, Flags);
      jkCreateCommand:
        App.DoCreateCommand(Name1, Func);
      jkDeleteCommand:
        App.DoDeleteCommand(Name1);
    end;
  except
    { raised again in the thread that waits }
    Error := TObject(AcquireExceptionObject);
  end;
end;

{ Tkapp_CallProc, var_proc, Tkapp_CommandProc }
function JobEventProc(Ev: PTclEvent; Flags: LongInt): LongInt; cdecl;
var
  Saved: TFPUExceptionMask;
  AJob: TJob;
begin
  { 1 tells Tcl that the event is done }
  Result := 1;
  EnterPascal(Saved);
  AJob := TJob(Ev^.Job);
  AJob.Execute;
  { wake up the waiting thread }
  RTLEventSetEvent(AJob.Done);
  LeavePascal(Saved);
end;

function TTkApp.Elsewhere: Boolean;
begin
  { Tcl may only be used in the thread that made it }
  Result := FThreadId <> Tcl_GetCurrentThread();
end;

procedure TTkApp.CheckThread;
begin
  if Elsewhere then
    raise EPyRuntimeError.Create('Calling Tcl from different apartment');
end;

{ WaitForMainloop and Tkapp_ThreadSend. The job is freed by the caller. }
procedure TTkApp.RunInThread(AJob: TObject);
var
  Job: TJob;
  Ev: PTclEvent;
  N: Integer;
begin
  Job := TJob(AJob);
  Job.App := Self;
  N := 0;
  { give the main loop a second to begin }
  while (N < 10) and not FDispatching do
  begin
    Sleep(100);
    Inc(N);
  end;
  if not FDispatching then
    raise EPyRuntimeError.Create('main thread is not in main loop');
  Job.Done := RTLEventCreate;
  try
    { Tcl frees the event }
    Ev := Tcl_Alloc(SizeOf(TTclEvent));
    Ev^.Proc := @JobEventProc;
    Ev^.Next := nil;
    Ev^.Job := Job;
    { the event waits in the queue of the other thread }
    Tcl_ThreadQueueEvent(FThreadId, Ev, TCL_QUEUE_TAIL);
    { wake up the main loop if it sleeps }
    Tcl_ThreadAlert(FThreadId);
    { until the job is done }
    RTLEventWaitFor(Job.Done);
  finally
    RTLEventDestroy(Job.Done);
  end;
  { the error of the job is raised here }
  if Job.Error <> nil then
    raise Job.Error;
end;

{ ---- TTkApp: creation ---- }

constructor TTkApp.Create(const ScreenName, BaseName, AClassName: string;
  Interactive, AWantObjects, WantTk, Sync: Boolean; const Use: string);
var
  Args, Argv0, Dir: string;
  Saved: TFPUExceptionMask;
begin
  inherited Create;
  { loads the libraries if needed }
  TclLoad(WantTk);
  FTimers := TFPList.Create;
  FWantObjects := AWantObjects;
  Saved := EnterTcl;
  try
    FInterp := Tcl_CreateInterp();
    FThreadId := Tcl_GetCurrentThread();
    { the 'exit' command can screw things up }
    Tcl_DeleteCommand(FInterp, 'exit');
    if ScreenName <> '' then
      { the screen for Tk on X11 }
      DoSetVar('env', 'DISPLAY', ScreenName, TCL_GLOBAL_ONLY);
    DoSetVar('tcl_interactive', '', Ord(Interactive), TCL_GLOBAL_ONLY);
    { this is used to get the application class; as in CPython, baseName
      goes to the profiles only }
    Argv0 := AClassName;
    if (Argv0 <> '') and (Argv0[1] in ['A'..'Z']) then
      Argv0[1] := LowerCase(Argv0[1]);
    DoSetVar('argv0', '', Argv0, TCL_GLOBAL_ONLY);
    { the script of Tcl looks for this }
    if not WantTk then
      DoSetVar('_tkinter_skip_tk_init', '', '1', TCL_GLOBAL_ONLY);
    { some initial arguments need to be in argv }
    Args := '';
    if Sync then
      Args := '-sync';
    if Use <> '' then
    begin
      if Sync then
        Args := Args + ' ';
      Args := Args + '-use ' + Use;
    end;
    if Args <> '' then
      DoSetVar('argv', '', Args, TCL_GLOBAL_ONLY);
    Dir := TclScriptDirectory;
    { only needed if Tcl does not find its scripts itself }
    if Dir <> '' then
      DoSetVar('tcl_library', '', Dir, TCL_GLOBAL_ONLY);
    AppInit(WantTk);
  finally
    LeaveTcl(Saved);
  end;
end;

{ Tcl_AppInit }
procedure TTkApp.AppInit(WithTk: Boolean);
begin
  { runs the start scripts of Tcl }
  if Tcl_Init(FInterp) = TCL_ERROR then
    RaiseTclError;
  if WithTk and (Tk_Init(FInterp) = TCL_ERROR) then
    RaiseTclError;
end;

destructor TTkApp.Destroy;
var
  Saved: TFPUExceptionMask;
begin
  if FTimers <> nil then
    { a timer takes itself off the list }
    while FTimers.Count > 0 do
      TObject(FTimers.Last).Free;
  FTimers.Free;
  if FInterp <> nil then
  begin
    Saved := EnterTcl;
    try
      { frees all windows and commands too }
      Tcl_DeleteInterp(FInterp);
    finally
      LeaveTcl(Saved);
    end;
  end;
  inherited Destroy;
end;

procedure TTkApp.LoadTk;
var
  Saved: TFPUExceptionMask;
begin
  CheckThread;
  { a second Tk_Init would be an error }
  if DoCall(TkArray(['info', 'exists', 'tk_version'])).AsInt = 0 then
  begin
    { the Tk library may not be loaded yet }
    TclLoad(True);
    Saved := EnterTcl;
    try
      if Tk_Init(FInterp) = TCL_ERROR then
        RaiseTclError;
    finally
      LeaveTcl(Saved);
    end;
  end;
end;

function TTkApp.InterpAddr: Pointer;
begin
  Result := FInterp;
end;

procedure TTkApp.WillDispatch;
begin
  { the program runs its own loop }
  FDispatching := True;
end;

{ ---- TTkApp: tracing ---- }

procedure TTkApp.SetTrace(const Func: TTkValue);
begin
  if Func.IsNone then
    FTrace := nil
  else if Func.Kind = tvCallback then
    FTrace := Func.Intf as ITkCallback
  else
    { Python finds out at the next command }
    raise EPyTypeError.Create('the trace function is not callable');
end;

function TTkApp.GetTrace: TTkValue;
begin
  if FTrace = nil then
    Result := TkNone
  else
    Result := MakeCallback(FTrace);
end;

{ TRACE: an error of the function stops the command }
procedure TTkApp.Trace(const Command: array of TTkValue);
begin
  if FTrace <> nil then
    FTrace.Invoke(TkArray([TkTuple(Command)]));
end;

function Element(const Name1, Name2: string): string;
begin
  { an item of an array }
  Result := Name1;
  if Name2 <> '' then
    Result := Name1 + '(' + Name2 + ')';
end;

{ ---- TTkApp: commands ---- }

{ Tkapp_Call: the arguments end at the first None }
function TTkApp.DoCall(const Args: TTkValueArray): TTkValue;
var
  Objv: array of PTclObj;
  Objc, N: Integer;
  Code: LongInt;
  Saved: TFPUExceptionMask;
begin
  Objv := nil;
  { one more, so that the array is never empty }
  SetLength(Objv, Length(Args) + 1);
  Objc := 0;
  Trace(Args);
  Saved := EnterTcl;
  try
    while (Objc < Length(Args)) and not Args[Objc].IsNone do
    begin
      Objv[Objc] := AsObj(Args[Objc]);
      { Tcl may free an argument without this }
      IncrRef(Objv[Objc]);
      Inc(Objc);
    end;
    Code := Tcl_EvalObjv(FInterp, Objc, PPTclObj(Objv),
      TCL_EVAL_DIRECT or TCL_EVAL_GLOBAL);
    if Code = TCL_ERROR then
      RaiseTclError;
    Result := ObjectResult;
  finally
    { only those that were made }
    for N := 0 to Objc - 1 do
      DecrRef(Objv[N]);
    LeaveTcl(Saved);
  end;
end;

function TTkApp.CallArray(const Args: TTkValueArray): TTkValue;
var
  Job: TJob;
  Used: TTkValueArray;
begin
  Used := Args;
  { a single tuple stands for all arguments }
  if (Length(Args) = 1) and (Args[0].Kind = tvTuple) then
    Used := Args[0].Items;
  if not Elsewhere then
    Exit(DoCall(Used));
  { let the right thread do it }
  Job := TJob.Create;
  try
    Job.Kind := jkCall;
    Job.Args := Used;
    RunInThread(Job);
    Result := Job.Res;
  finally
    Job.Free;
  end;
end;

function TTkApp.Call(const Args: array of TTkValue): TTkValue;
begin
  Result := CallArray(TkArray(Args));
end;

function TTkApp.EvalResult(Code: LongInt; Saved: TFPUExceptionMask): string;
begin
  { Pascal errors may be raised from here on }
  LeaveTcl(Saved);
  if Code = TCL_ERROR then
    RaiseTclError;
  Result := ObjText(Tcl_GetObjResult(FInterp));
end;

function TTkApp.Eval(const Script: string): string;
var
  Obj: PTclObj;
  Saved: TFPUExceptionMask;
  Code: LongInt;
begin
  CheckText(Script);
  CheckThread;
  Trace(['eval', Script]);
  Saved := EnterTcl;
  Obj := NewText(Script);
  { needed until the script has ended }
  IncrRef(Obj);
  Code := Tcl_EvalObjEx(FInterp, Obj, 0);
  DecrRef(Obj);
  Result := EvalResult(Code, Saved);
end;

function TTkApp.EvalFile(const FileName: string): string;
var
  Saved: TFPUExceptionMask;
begin
  CheckText(FileName);
  CheckThread;
  Trace(['source', FileName]);
  Saved := EnterTcl;
  Result := EvalResult(Tcl_EvalFile(FInterp, PAnsiChar(FileName)), Saved);
end;

function TTkApp.RecordScript(const Script: string): string;
var
  Saved: TFPUExceptionMask;
begin
  CheckText(Script);
  CheckThread;
  Trace(['history', 'add', Script, 'exec']);
  Saved := EnterTcl;
  Result := EvalResult(Tcl_RecordAndEval(FInterp, PAnsiChar(Script),
    TCL_NO_EVAL), Saved);
end;

procedure TTkApp.AddErrorInfo(const Msg: string);
var
  Obj: PTclObj;
begin
  CheckText(Msg);
  CheckThread;
  Obj := NewText(Msg);
  IncrRef(Obj);
  Tcl_AppendObjToErrorInfo(FInterp, Obj);
  DecrRef(Obj);
end;

function TTkApp.ExprString(const S: string): string;
var
  Saved: TFPUExceptionMask;
begin
  CheckText(S);
  CheckThread;
  Trace(['expr', S]);
  Saved := EnterTcl;
  Result := EvalResult(Tcl_ExprString(FInterp, PAnsiChar(S)), Saved);
end;

function TTkApp.ExprLong(const S: string): Int64;
var
  Saved: TFPUExceptionMask;
  Code: LongInt;
  { a C long: 32 bits on Windows }
  V: {$IFDEF WINDOWS}LongInt{$ELSE}NativeInt{$ENDIF};
begin
  CheckText(S);
  CheckThread;
  Trace(['expr', S]);
  V := 0;
  Saved := EnterTcl;
  Code := Tcl_ExprLong(FInterp, PAnsiChar(S), @V);
  { raises the error, if any }
  EvalResult(Code, Saved);
  Result := V;
end;

function TTkApp.ExprDouble(const S: string): Double;
var
  Saved: TFPUExceptionMask;
  Code: LongInt;
begin
  CheckText(S);
  CheckThread;
  Trace(['expr', S]);
  Result := 0;
  Saved := EnterTcl;
  Code := Tcl_ExprDouble(FInterp, PAnsiChar(S), @Result);
  EvalResult(Code, Saved);
end;

function TTkApp.ExprBoolean(const S: string): Boolean;
var
  Saved: TFPUExceptionMask;
  Code, V: LongInt;
begin
  CheckText(S);
  CheckThread;
  Trace(['expr', S]);
  V := 0;
  Saved := EnterTcl;
  Code := Tcl_ExprBoolean(FInterp, PAnsiChar(S), @V);
  EvalResult(Code, Saved);
  Result := V <> 0;
end;

{ PythonCmd_Error }
procedure KeepError;
begin
  { only the last error is kept }
  ExcInCmd.Free;
  { the object must live on after the except block }
  ExcInCmd := TObject(AcquireExceptionObject);
  { the main loop stops because of this }
  ErrorInCmd := True;
end;

{ PythonCmd }
function CommandProc(ClientData: Pointer; Interp: PTclInterp;
  Objc: LongInt; Objv: PPTclObj): LongInt; cdecl;
var
  Args: TTkValueArray;
  Res: TTkValue;
  App: TTkApp;
  Func: ITkCallback;
  N: Integer;
  Saved: TFPUExceptionMask;
begin
  { Tcl calls this for a command of the program }
  EnterPascal(Saved);
  Result := TCL_OK;
  try
    { the command may be deleted while it runs }
    App := TCommandData(ClientData).App;
    Func := TCommandData(ClientData).Func;
    Args := nil;
    SetLength(Args, Objc - 1);
    for N := 0 to Objc - 2 do
      { the first word is the name of the command }
      Args[N] := ObjText(Objv[N + 1]);
    Res := Func.Invoke(Args);
    Tcl_SetObjResult(Interp, App.AsObj(Res));
  except
    KeepError;
    { the error is raised later, by the main loop }
    Result := TCL_ERROR;
  end;
  LeavePascal(Saved);
end;

{ PythonCmdDelete }
procedure CommandDeleted(ClientData: Pointer); cdecl;
begin
  { Tcl calls this when the command goes }
  TCommandData(ClientData).Free;
end;

procedure TTkApp.DoCreateCommand(const Name: string;
  const Func: ITkCallback);
var
  Data: TCommandData;
  Saved: TFPUExceptionMask;
begin
  Data := TCommandData.Create;
  Data.App := Self;
  Data.Func := Func;
  Saved := EnterTcl;
  try
    if Tcl_CreateObjCommand(FInterp, PAnsiChar(Name), @CommandProc, Data,
      @CommandDeleted) = nil then
    begin
      { Tcl does not know about Data, so it must be freed here }
      Data.Free;
      raise ETclError.Create('can''t create Tcl command');
    end;
  finally
    LeaveTcl(Saved);
  end;
end;

procedure TTkApp.CreateCommand(const Name: string; const Func: TTkValue);
var
  Job: TJob;
begin
  CheckText(Name);
  if Func.Kind <> tvCallback then
    raise EPyTypeError.Create('command not callable');
  Trace(['proc', Name, TkTuple([]), Func]);
  { the same choice of the thread as in CallArray }
  if not Elsewhere then
  begin
    DoCreateCommand(Name, Func.Intf as ITkCallback);
    Exit;
  end;
  Job := TJob.Create;
  try
    Job.Kind := jkCreateCommand;
    Job.Name1 := Name;
    Job.Func := Func.Intf as ITkCallback;
    RunInThread(Job);
  finally
    Job.Free;
  end;
end;

procedure TTkApp.DoDeleteCommand(const Name: string);
var
  Saved: TFPUExceptionMask;
begin
  Saved := EnterTcl;
  try
    if Tcl_DeleteCommand(FInterp, PAnsiChar(Name)) = -1 then
      raise ETclError.Create('can''t delete Tcl command');
  finally
    LeaveTcl(Saved);
  end;
end;

procedure TTkApp.DeleteCommand(const Name: string);
var
  Job: TJob;
begin
  CheckText(Name);
  Trace(['rename', Name, '']);
  if not Elsewhere then
  begin
    DoDeleteCommand(Name);
    Exit;
  end;
  Job := TJob.Create;
  try
    Job.Kind := jkDeleteCommand;
    Job.Name1 := Name;
    RunInThread(Job);
  finally
    Job.Free;
  end;
end;

{ ---- TTkApp: variables ---- }

function PartName(const Name2: string): PAnsiChar;
begin
  { nil: no array, just the variable }
  if Name2 = '' then
    Result := nil
  else
    Result := PAnsiChar(Name2);
end;

function TTkApp.DoGetVar(const Name1, Name2: string;
  Flags: Integer): TTkValue;
var
  Obj: PTclObj;
  Saved: TFPUExceptionMask;
begin
  Saved := EnterTcl;
  try
    Obj := Tcl_GetVar2Ex(FInterp, PAnsiChar(Name1), PartName(Name2),
      Flags);
    if Obj = nil then
      RaiseTclError;
    if FWantObjects then
      Result := FromObj(Obj)
    else
      Result := ObjText(Obj);
  finally
    LeaveTcl(Saved);
  end;
end;

procedure TTkApp.DoSetVar(const Name1, Name2: string;
  const Value: TTkValue; Flags: Integer);
var
  Saved: TFPUExceptionMask;
begin
  if Flags and TCL_GLOBAL_ONLY <> 0 then
    Trace(['uplevel', '#0', 'set', Element(Name1, Name2), Value])
  else
    Trace(['set', Element(Name1, Name2), Value]);
  Saved := EnterTcl;
  try
    if Tcl_SetVar2Ex(FInterp, PAnsiChar(Name1), PartName(Name2),
      AsObj(Value), Flags) = nil then
      RaiseTclError;
  finally
    LeaveTcl(Saved);
  end;
end;

procedure TTkApp.DoUnsetVar(const Name1, Name2: string; Flags: Integer);
var
  Saved: TFPUExceptionMask;
begin
  if Flags and TCL_GLOBAL_ONLY <> 0 then
    Trace(['uplevel', '#0', 'unset', Element(Name1, Name2)])
  else
    Trace(['unset', Element(Name1, Name2)]);
  Saved := EnterTcl;
  try
    if Tcl_UnsetVar2(FInterp, PAnsiChar(Name1), PartName(Name2), Flags) =
      TCL_ERROR then
      RaiseTclError;
  finally
    LeaveTcl(Saved);
  end;
end;

{ var_invoke }
function VarJob(App: TTkApp; Kind: TJobKind; const Name1, Name2: string;
  const Value: TTkValue; Flags: Integer): TTkValue;
var
  Job: TJob;
begin
  CheckText(Name1);
  CheckText(Name2);
  Job := TJob.Create;
  try
    Job.Kind := Kind;
    Job.Name1 := Name1;
    Job.Name2 := Name2;
    Job.Value := Value;
    Job.Flags := Flags;
    if App.Elsewhere then
      App.RunInThread(Job)
    else
    begin
      Job.App := App;
      Job.Execute;
      { the job caught it, as it would for another thread }
      if Job.Error <> nil then
        raise Job.Error;
    end;
    Result := Job.Res;
  finally
    Job.Free;
  end;
end;

function TTkApp.GetVar(const Name, Index: string): TTkValue;
begin
  Result := VarJob(Self, jkGetVar, Name, Index, TkNone, TCL_LEAVE_ERR_MSG);
end;

function TTkApp.GlobalGetVar(const Name, Index: string): TTkValue;
begin
  Result := VarJob(Self, jkGetVar, Name, Index, TkNone,
    TCL_LEAVE_ERR_MSG or TCL_GLOBAL_ONLY);
end;

procedure TTkApp.SetVar(const Name: string; const Value: TTkValue);
begin
  VarJob(Self, jkSetVar, Name, '', Value, TCL_LEAVE_ERR_MSG);
end;

procedure TTkApp.SetVar(const Name, Index: string; const Value: TTkValue);
begin
  VarJob(Self, jkSetVar, Name, Index, Value, TCL_LEAVE_ERR_MSG);
end;

procedure TTkApp.GlobalSetVar(const Name: string; const Value: TTkValue);
begin
  VarJob(Self, jkSetVar, Name, '', Value,
    TCL_LEAVE_ERR_MSG or TCL_GLOBAL_ONLY);
end;

procedure TTkApp.GlobalSetVar(const Name, Index: string;
  const Value: TTkValue);
begin
  VarJob(Self, jkSetVar, Name, Index, Value,
    TCL_LEAVE_ERR_MSG or TCL_GLOBAL_ONLY);
end;

procedure TTkApp.UnsetVar(const Name, Index: string);
begin
  VarJob(Self, jkUnsetVar, Name, Index, TkNone, TCL_LEAVE_ERR_MSG);
end;

procedure TTkApp.GlobalUnsetVar(const Name, Index: string);
begin
  VarJob(Self, jkUnsetVar, Name, Index, TkNone,
    TCL_LEAVE_ERR_MSG or TCL_GLOBAL_ONLY);
end;

{ ---- TTkApp: Tcl to Python ---- }

{ A Tcl_Obj, with a reference to it, of a str or a Tcl_Obj. }
function TextObj(const V: TTkValue; const What: string): PTclObj;
var
  T: string;
begin
  case V.Kind of
    { the text or the object; anything else is a wrong argument }
    tvObj:
      Result := (V.Intf as ITclObj).Obj;
    tvStr, tvBigInt, tvBytes, tvObject:
      begin
        Result := NewText(V.AsStr);
      end;
  else
    raise EPyTypeError.Create(What + '() argument must be str');
  end;
  IncrRef(Result);
end;

function TTkApp.GetInt(const V: TTkValue): Int64;
var
  Obj: PTclObj;
begin
  { no need to ask Tcl }
  if V.Kind in [tvInt, tvBool] then
    Exit(V.I);
  Obj := TextObj(V, 'getint');
  try
    if Tcl_GetWideIntFromObj(FInterp, Obj, @Result) <> TCL_OK then
      RaiseTclError;
  finally
    DecrRef(Obj);
  end;
end;

function TTkApp.GetDouble(const V: TTkValue): Double;
var
  Obj: PTclObj;
begin
  if V.Kind = tvFloat then
    Exit(V.F);
  if V.Kind in [tvInt, tvBool] then
    Exit(V.I);
  Obj := TextObj(V, 'getdouble');
  try
    if Tcl_GetDoubleFromObj(FInterp, Obj, @Result) <> TCL_OK then
      RaiseTclError;
  finally
    DecrRef(Obj);
  end;
end;

function TTkApp.GetBoolean(const V: TTkValue): Boolean;
var
  Obj: PTclObj;
  Flag: LongInt;
begin
  { Tcl knows yes, no, on, off and others }
  if V.Kind in [tvInt, tvBool] then
    Exit(V.I <> 0);
  Obj := TextObj(V, 'getboolean');
  try
    if Tcl_GetBooleanFromObj(FInterp, Obj, @Flag) <> TCL_OK then
      RaiseTclError;
    Result := Flag <> 0;
  finally
    DecrRef(Obj);
  end;
end;

function TTkApp.SplitList(const V: TTkValue): TTkValue;
var
  Obj: PTclObj;
  Objv: PPTclObj;
  Len: NativeInt;
  N: Integer;
begin
  { split already }
  if V.Kind = tvTuple then
    Exit(V);
  Obj := TextObj(V, 'splitlist');
  try
    Len := 0;
    if Tcl_ListObjGetElements(FInterp, Obj, @Len, @Objv) = TCL_ERROR then
      RaiseTclError;
    Result := MakeValue(tvTuple);
    SetLength(Result.Items, Len);
    for N := 0 to Len - 1 do
      { the elements keep their types only if the list had one }
      if V.Kind = tvObj then
        Result.Items[N] := FromObj(Objv[N])
      else
        Result.Items[N] := ObjText(Objv[N]);
  finally
    DecrRef(Obj);
  end;
end;

function TTkApp.SplitStrings(const V: TTkValue): TStringArray;
var
  T: TTkValue;
  N: Integer;
begin
  T := SplitList(V);
  Result := nil;
  SetLength(Result, Length(T.Items));
  for N := 0 to High(Result) do
    Result[N] := T.Items[N].AsStr;
end;

{ ---- TTkApp: files and timers ---- }

procedure FileProc(ClientData: Pointer; Mask: LongInt); cdecl;
var
  Saved: TFPUExceptionMask;
  Func: ITkCallback;
begin
  { Tcl calls this when the file is ready }
  EnterPascal(Saved);
  try
    Func := TFileData(ClientData).Func;
    Func.Invoke(TkArray([TFileData(ClientData).Fd, Mask]));
  except
    { no error may pass through the C code }
    KeepError;
  end;
  LeavePascal(Saved);
end;

procedure DropFileData(Fd: Integer);
var
  N: Integer;
begin
  { frees what belongs to the file }
  for N := FileDatas.Count - 1 downto 0 do
    if TFileData(FileDatas[N]).Fd = Fd then
    begin
      TFileData(FileDatas[N]).Free;
      FileDatas.Delete(N);
    end;
end;

procedure TTkApp.CreateFileHandler(Fd, Mask: Integer;
  const Func: TTkValue);
var
  Data: TFileData;
begin
  CheckThread;
  if Func.Kind <> tvCallback then
    raise EPyTypeError.Create('bad argument list');
  { not on Windows }
  if not Assigned(Tcl_CreateFileHandler) then
    raise EPyNotImplementedError.Create('Tcl has no file handlers here');
  Trace(['#', 'createfilehandler', Fd, Mask, Func]);
  Data := TFileData.Create;
  Data.Func := Func.Intf as ITkCallback;
  Data.Fd := Fd;
  { a second handler of a file replaces the first }
  Tcl_CreateFileHandler(Fd, Mask, @FileProc, Data);
  DropFileData(Fd);
  FileDatas.Add(Data);
end;

procedure TTkApp.DeleteFileHandler(Fd: Integer);
begin
  CheckThread;
  if not Assigned(Tcl_DeleteFileHandler) then
    raise EPyNotImplementedError.Create('Tcl has no file handlers here');
  Trace(['#', 'deletefilehandler', Fd]);
  Tcl_DeleteFileHandler(Fd);
  DropFileData(Fd);
end;

procedure TimerProc(ClientData: Pointer); cdecl;
var
  Saved: TFPUExceptionMask;
  Func: ITkCallback;
begin
  EnterPascal(Saved);
  try
    Func := TTkTimerToken(ClientData).FFunc;
    { a timer runs only once }
    TTkTimerToken(ClientData).FToken := nil;
    { clear it first, as Func may set a new timer }
    TTkTimerToken(ClientData).FFunc := nil;
    if Func <> nil then
      Func.Invoke(nil);
  except
    KeepError;
  end;
  LeavePascal(Saved);
end;

function TTkApp.CreateTimerHandler(Milliseconds: Integer;
  const Func: TTkValue): TTkTimerToken;
begin
  CheckThread;
  if Func.Kind <> tvCallback then
    raise EPyTypeError.Create('bad argument list');
  Trace(['after', Milliseconds, Func]);
  Result := TTkTimerToken.Create;
  Result.FApp := Self;
  Result.FFunc := Func.Intf as ITkCallback;
  { freed with the interpreter, if not before }
  FTimers.Add(Result);
  Result.FToken := Tcl_CreateTimerHandler(Milliseconds, @TimerProc, Result);
end;

destructor TTkTimerToken.Destroy;
begin
  DeleteTimerHandler;
  if FApp <> nil then
    FApp.FTimers.Extract(Self);
  inherited Destroy;
end;

procedure TTkTimerToken.DeleteTimerHandler;
begin
  if FToken <> nil then
    { Tcl must not call it any more }
    Tcl_DeleteTimerHandler(FToken);
  FToken := nil;
  FFunc := nil;
end;

{ ---- TTkApp: the main loop ---- }

procedure TTkApp.MainLoop(Threshold: Integer);
var
  Saved: TFPUExceptionMask;
  E: TObject;
begin
  CheckThread;
  { without Tk there are no windows to wait for }
  if not Assigned(Tk_GetNumMainWindows) then
    Exit;
  { other threads may send their work now }
  FDispatching := True;
  QuitMainLoop := False;
  Saved := EnterTcl;
  while (Tk_GetNumMainWindows() > Threshold) and not QuitMainLoop and
    not ErrorInCmd do
    { 0 waits for the next event }
    if Tcl_DoOneEvent(0) < 0 then
      Break;
  LeaveTcl(Saved);
  FDispatching := False;
  QuitMainLoop := False;
  { an error in a handler ends the loop and is raised here }
  if ErrorInCmd then
  begin
    ErrorInCmd := False;
    E := ExcInCmd;
    ExcInCmd := nil;
    if E <> nil then
      raise E;
  end;
end;

function TTkApp.DoOneEvent(Flags: Integer): Boolean;
var
  Saved: TFPUExceptionMask;
begin
  Saved := EnterTcl;
  { one round, for programs with their own loop }
  Result := Tcl_DoOneEvent(Flags) <> 0;
  LeaveTcl(Saved);
end;

procedure TTkApp.Quit;
begin
  QuitMainLoop := True;
end;

{ ---- Event ---- }

const
  EVENT_FORMAT = '%# %b %f %h %k %s %t %w %x %y %A %E %K %N %W %T %X %Y %D';
  EVENT_FIELDS: array[0..18] of string = ('serial', 'num', 'focus',
    'height', 'keycode', 'state', 'time', 'width', 'x', 'y', 'char',
    'send_event', 'keysym', 'keysym_num', 'widget', 'type', 'x_root',
    'y_root', 'delta');
  EVENT_NAMES: array[TEventType] of string = ('', 'KeyPress', 'KeyRelease',
    'ButtonPress', 'ButtonRelease', 'Motion', 'Enter', 'Leave', 'FocusIn',
    'FocusOut', 'Keymap', 'Expose', 'GraphicsExpose', 'NoExpose',
    'Visibility', 'Create', 'Destroy', 'Unmap', 'Map', 'MapRequest',
    'Reparent', 'Configure', 'ConfigureRequest', 'Gravity',
    'ResizeRequest', 'Circulate', 'CirculateRequest', 'Property',
    'SelectionClear', 'SelectionRequest', 'Selection', 'Colormap',
    'ClientMessage', 'Mapping', 'VirtualEvent', 'Activate', 'Deactivate',
    'MouseWheel');

function TTkEvent.RawText(const Field: string): string;
var
  N: Integer;
begin
  for N := 0 to High(EVENT_FIELDS) do
    if EVENT_FIELDS[N] = Field then
      Exit(FRaw[N]);
  raise EPyAttributeError.Create('''Event'' object has no attribute ''' +
    Field + '''');
end;

function TTkEvent.Defined(const Field: string): Boolean;
begin
  { Tk puts this for a field that the event does not have }
  Result := RawText(Field) <> '??';
end;

{ getint_event, with 0 for what is no number }
function TTkEvent.IntField(Index: Integer): Int64;
var
  Code: Integer;
begin
  Val(FRaw[Index], Result, Code);
  if Code <> 0 then
    Result := 0;
end;

{ Misc._substitute }
procedure TTkEvent.Fill(ARoot: TMisc; const Args: TTkValueArray);
var
  N: Integer;
begin
  FTk := ARoot.Tk;
  for N := 0 to High(FRaw) do
    { the fields come in the order of the format }
    FRaw[N] := Args[N].AsStr;
  Serial := IntField(0);
  Num := IntField(1);
  if FRaw[2] <> '??' then
    Focus := FTk.GetBoolean(FRaw[2]);
  Height := IntField(3);
  KeyCode := IntField(4);
  State := IntField(5);
  Time := IntField(6);
  Width := IntField(7);
  X := IntField(8);
  Y := IntField(9);
  if FRaw[10] <> '??' then
    Char := FRaw[10];
  if FRaw[11] <> '??' then
    SendEvent := FTk.GetBoolean(FRaw[11]);
  if FRaw[12] <> '??' then
    KeySym := FRaw[12];
  KeySymNum := IntField(13);
  WidgetName := FRaw[14];
  try
    Widget := ARoot.NameToWidget(WidgetName);
  except
    { a window that Tk made itself, or one that is gone }
    on EPyKeyError do
      Widget := nil;
  end;
  TypeText := FRaw[15];
  { the number of the X11 event }
  N := StrToIntDef(TypeText, 0);
  if (N >= 2) and (N <= 38) then
    EventType := TEventType(N - 1);
  XRoot := IntField(16);
  YRoot := IntField(17);
  Delta := IntField(18);
end;

function TTkEvent.EventRepr: string;
const
  MODS: array[0..12] of string = ('Shift', 'Lock', 'Control', 'Mod1',
    'Mod2', 'Mod3', 'Mod4', 'Mod5', 'Button1', 'Button2', 'Button3',
    'Button4', 'Button5');

  procedure Add(const Key, Value: string);
  begin
    { adds one field to the text }
    Result := Result + ' ' + Key + '=' + Value;
  end;

  procedure AddRaw(const Key: string);
  begin
    if Defined(Key) then
      Add(Key, RawText(Key));
  end;

var
  S: string;
  N, Rest, Code: Integer;
begin
  if EventType = etUnknown then
    Result := '<' + TypeText + ' event'
  else
    Result := '<' + EVENT_NAMES[EventType] + ' event';
  if SendEvent then
    Add('send_event', 'True');
  { a virtual event may have no number here }
  Val(FRaw[5], Rest, Code);
  if Code <> 0 then
    AddRaw('state')
  else if Rest <> 0 then
  begin
    S := '';
    { the names of the pressed keys and buttons }
    for N := 0 to High(MODS) do
      if Rest and (1 shl N) <> 0 then
      begin
        if S <> '' then
          S := S + '|';
        S := S + MODS[N];
      end;
    { bits without a name are shown as a number }
    Rest := Rest and not ((1 shl Length(MODS)) - 1);
    if (Rest <> 0) or (S = '') then
    begin
      if S <> '' then
        S := S + '|';
      S := S + '0x' + LowerCase(IntToHex(Rest, 1));
    end;
    Add('state', S);
  end;
  AddRaw('keysym');
  AddRaw('keycode');
  if Char <> '' then
    Add('char', PyStrRepr(Char));
  AddRaw('num');
  if Delta <> 0 then
    Add('delta', IntToStr(Delta));
  if Defined('focus') then
    if Focus then
      Add('focus', 'True')
    else
      Add('focus', 'False');
  AddRaw('x');
  AddRaw('y');
  AddRaw('width');
  AddRaw('height');
  Result := Result + '>';
end;

{ ---- CallWrapper and its kin ---- }

constructor TCallWrapper.Create(const AFunc: ITkCallback; ASubst: Boolean;
  ARoot: TTk);
begin
  inherited Create;
  FFunc := AFunc;
  FSubst := ASubst;
  FRoot := ARoot;
end;

function TCallWrapper.WantsEvent: Boolean;
begin
  Result := False;
end;

function TCallWrapper.Invoke(const Args: TTkValueArray): TTkValue;
var
  Event: TTkEvent;
begin
  Result := TkNone;
  try
    { an event comes with all fields as arguments }
    if FSubst and (Length(Args) = Length(EVENT_FIELDS)) then
    begin
      Event := TTkEvent.Create;
      try
        Event.Fill(FRoot, Args);
        FFunc.InvokeEvent(Event);
        Result := Event.Result;
      finally
        Event.Free;
      end;
    end
    else
      Result := FFunc.Invoke(Args);
  except
    on E: EAbort do
      { a silent error, by the custom of Pascal }
      ;
    on E: Exception do
    begin
      { the end of the program is wanted }
      if (E is EPyError) and (EPyError(E).PyName = 'SystemExit') then
        raise;
      { other errors are reported, and the program goes on }
      FRoot.ReportCallbackException(E);
    end;
  end;
end;

procedure TCallWrapper.InvokeEvent(Event: TTkEvent);
begin
  FFunc.InvokeEvent(Event);
end;

function TAfterCall.WantsEvent: Boolean;
begin
  Result := False;
end;

function TAfterCall.Invoke(const Args: TTkValueArray): TTkValue;
var
  Func: ITkCallback;
  Given: TTkValueArray;
begin
  { kept here, as this object may be freed on the way }
  Func := FFunc;
  Given := FArgs;
  { Python does this when Func has returned; here Func may free the
    widget }
  try
    FWidget.DeleteCommand(FName);
  except
    on ETclError do
      { deleted already }
      ;
  end;
  Result := Func.Invoke(Given);
end;

procedure TAfterCall.InvokeEvent(Event: TTkEvent);
begin
  Event.Result := Invoke(nil);
end;

function TSetIt.WantsEvent: Boolean;
begin
  Result := False;
end;

function TSetIt.Invoke(const Args: TTkValueArray): TTkValue;
begin
  Result := TkNone;
  { set the variable first, then tell the program }
  FVar.SetValue(FValue);
  if FCallback <> nil then
    FCallback.Invoke(TkConcat([FValue], Args));
end;

procedure TSetIt.InvokeEvent(Event: TTkEvent);
begin
  Event.Result := Invoke(nil);
end;

constructor TTkErrorCall.Create(AIsExit: Boolean);
begin
  inherited Create;
  FIsExit := AIsExit;
end;

function TTkErrorCall.WantsEvent: Boolean;
begin
  Result := False;
end;

{ _tkerror, _exit }
function TTkErrorCall.Invoke(const Args: TTkValueArray): TTkValue;
var
  E: ETkExit;
begin
  Result := TkNone;
  if not FIsExit then
    Exit;
  { the command exit of Tcl, with its exit code }
  E := ETkExit.Create('0');
  if Args <> nil then
  begin
    E.Message := Args[0].AsStr;
    { a text that is no number means failure }
    if not TryStrToInt(Trim(E.Message), E.Code) then
      E.Code := 1;
  end;
  raise E;
end;

procedure TTkErrorCall.InvokeEvent(Event: TTkEvent);
begin
  Event.Result := Invoke(nil);
end;

function NewCommandName: string;
begin
  { no two commands may have the same name }
  Inc(CallbackNum);
  Result := IntToStr(CallbackNum) + 'callback';
end;

procedure AddString(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

procedure RemoveString(var A: TStringArray; const S: string);
var
  N: Integer;
begin
  { only the first one, if it is there more than once }
  for N := 0 to High(A) do
    if A[N] = S then
    begin
      System.Delete(A, N, 1);
      Exit;
    end;
end;

{ ---- The default root ---- }

procedure NoDefaultRoot;
begin
  SupportDefaultRoot := False;
  DefaultRoot := nil;
end;

procedure NeedDefaultRoot;
begin
  if not SupportDefaultRoot then
    raise EPyRuntimeError.Create('No master specified and tkinter is ' +
      'configured to not support default root');
end;

function GetDefaultRoot(const What: string): TTk;
begin
  NeedDefaultRoot;
  if DefaultRoot = nil then
  begin
    if What <> '' then
      raise EPyRuntimeError.Create('Too early to ' + What +
        ': no default root window');
    { the new window makes itself the default root }
    TTk.Create;
  end;
  Result := DefaultRoot;
end;

function GetTempRoot: TTk;
begin
  NeedDefaultRoot;
  Result := DefaultRoot;
  if Result = nil then
  begin
    { this window must not become the default root }
    SupportDefaultRoot := False;
    try
      Result := TTk.Create;
    finally
      SupportDefaultRoot := True;
    end;
    Result.Withdraw;
    Result.FTemporary := True;
  end;
end;

procedure DestroyTempRoot(Master: TMisc);
begin
  if (Master is TTk) and TTk(Master).FTemporary then
    Master.Free;
end;

procedure MainLoop(N: Integer);
begin
  { of the default root; without one it is an error }
  GetDefaultRoot('run the main loop').Tk.MainLoop(N);
end;

function Tcl(const ScreenName, BaseName, AClassName: string;
  UseTk: Boolean): TTk;
begin
  Result := TTk.Create(ScreenName, BaseName, AClassName, UseTk);
end;

var
  StdinReady: Boolean = False;

{$IFDEF WINDOWS}
function KbHit: LongInt; cdecl; external 'msvcrt' name '_kbhit';
{$ENDIF}

{ MyFileProc }
procedure StdinProc(Data: Pointer; Mask: LongInt); cdecl;
begin
  StdinReady := True;
  if (Data <> nil) or (Mask = 0) then ;
end;

procedure TkEventHook;
var
  Saved: TFPUExceptionMask;
  Got: LongInt;
  E: TObject;
  Name: string;
begin
  StdinReady := False;
  ErrorInCmd := False;
  Saved := EnterTcl;
  {$IFDEF UNIX}
  Tcl_CreateFileHandler(StdInputHandle, TCL_READABLE, @StdinProc, nil);
  {$ENDIF}
  while not ErrorInCmd and not StdinReady do
  begin
    {$IFDEF WINDOWS}
    if KbHit() <> 0 then
      Break;
    {$ENDIF}
    Got := Tcl_DoOneEvent(TCL_DONT_WAIT);
    if Got < 0 then
      Break;
    { nothing to do: 20 milliseconds, as in Python }
    if Got = 0 then
      Sleep(20);
  end;
  {$IFDEF UNIX}
  Tcl_DeleteFileHandler(StdInputHandle);
  {$ENDIF}
  LeaveTcl(Saved);
  if not ErrorInCmd then
    Exit;
  { PyErr_Print() }
  ErrorInCmd := False;
  E := ExcInCmd;
  ExcInCmd := nil;
  if E = nil then
    Exit;
  Name := E.ClassName;
  if E is EPyError then
    Name := EPyError(E).PyName;
  if (E is Exception) and (Exception(E).Message <> '') then
    Name := Name + ': ' + Exception(E).Message;
  WriteLn(StdErr, Name);
  Flush(StdErr);
  E.Free;
end;

function TkInput(const Prompt: string): string;
begin
  Write(Output, Prompt);
  Flush(Output);
  { no hook without a window, or if the last reading got more lines }
  if (TextRec(Input).BufPos >= TextRec(Input).BufEnd) and
    Assigned(Tk_GetNumMainWindows) and (Tk_GetNumMainWindows() > 0) then
    TkEventHook;
  if EOF(Input) then
    raise EPyEOFError.Create('EOF when reading a line');
  ReadLn(Input, Result);
end;

function ImageNames: TStringArray;
begin
  Result := GetDefaultRoot('use image_names()').ImageNames;
end;

function ImageTypes: TStringArray;
begin
  Result := GetDefaultRoot('use image_types()').ImageTypes;
end;

{ ---- Variable ---- }

constructor TVariable.Create(AMaster: TMisc);
begin
  inherited Create;
  Setup(AMaster, TkNone, '');
end;

constructor TVariable.Create(AMaster: TMisc; const AValue: TTkValue;
  const AName: string);
begin
  inherited Create;
  Setup(AMaster, AValue, AName);
end;

procedure TVariable.Setup(AMaster: TMisc; const AValue: TTkValue;
  const AName: string);
begin
  if AMaster = nil then
    AMaster := GetDefaultRoot('create variable');
  FRoot := AMaster.Root;
  FTk := AMaster.Tk;
  SetOwner(AMaster);
  { a variable of the program, or a new one with its own name }
  if AName <> '' then
    FName := AName
  else
  begin
    FName := 'PY_VAR' + IntToStr(VarNum);
    Inc(VarNum);
  end;
  if not AValue.IsNone then
    { with a value }
    Initialize(AValue)
  { without a value, one that exists already is kept }
  else if not FTk.GetBoolean(FTk.Call(['info', 'exists', FName])) then
    Initialize(DefaultValue);
end;

destructor TVariable.Destroy;
var
  N: string;
begin
  if FTk <> nil then
    try
      { the variable goes with the object }
      if FTk.GetBoolean(FTk.Call(['info', 'exists', FName])) then
        FTk.GlobalUnsetVar(FName);
      { the commands of its traces too }
      for N in FTclCommands do
        FTk.DeleteCommand(N);
    except
      on ETclError do
        ;
    end;
  inherited Destroy;
end;

function TVariable.DefaultValue: TTkValue;
begin
  Result := '';
end;

function TVariable.TclName: string;
begin
  Result := FName;
end;

procedure TVariable.SetValue(const AValue: TTkValue);
begin
  FTk.GlobalSetVar(FName, AValue);
end;

procedure TVariable.Initialize(const AValue: TTkValue);
begin
  SetValue(AValue);
end;

function TVariable.Get: TTkValue;
begin
  Result := FTk.GlobalGetVar(FName);
end;

function TVariable.RegisterFunc(const Callback: TTkValue): string;
begin
  if Callback.Kind <> tvCallback then
    raise EPyTypeError.Create('command not callable');
  Result := NewCommandName;
  { errors of the handler are reported like those of a widget }
  FTk.CreateCommand(Result, MakeCallback(TCallWrapper.Create(
    Callback.Intf as ITkCallback, False, FRoot)));
  AddString(FTclCommands, Result);
end;

function TVariable.TraceAdd(const Mode, Callback: TTkValue): string;
begin
  Result := RegisterFunc(Callback);
  { the command is a list, as Tcl puts its own arguments behind it }
  FTk.Call(['trace', 'add', 'variable', FName, Mode, TkTuple([Result])]);
end;

{ Delete the command if no trace uses it any more. }
procedure TVariable.DropCommand(const CbName: string);
var
  T: TTraceInfo;
begin
  { the same command may serve other traces }
  for T in TraceInfo do
    if FTk.SplitStrings(T.Command)[0] = CbName then
      Exit;
  FTk.DeleteCommand(CbName);
  RemoveString(FTclCommands, CbName);
end;

procedure TVariable.TraceRemove(const Mode: TTkValue; const CbName: string);
begin
  FTk.Call(['trace', 'remove', 'variable', FName, Mode, CbName]);
  DropCommand(CbName);
end;

function TVariable.TraceInfo: TTraceInfoArray;
var
  T, One: TTkValue;
  N: Integer;
begin
  T := FTk.SplitList(FTk.Call(['trace', 'info', 'variable', FName]));
  Result := nil;
  SetLength(Result, Length(T.Items));
  for N := 0 to High(Result) do
  begin
    One := FTk.SplitList(T.Items[N]);
    Result[N].Modes := FTk.SplitStrings(One.Items[0]);
    Result[N].Command := One.Items[1].AsStr;
  end;
end;

function TVariable.TraceVariable(const Mode: string;
  const Callback: TTkValue): string;
begin
  Result := RegisterFunc(Callback);
  { the older form of the command }
  FTk.Call(['trace', 'variable', FName, Mode, Result]);
end;

procedure TVariable.TraceVDelete(const Mode, CbName: string);
begin
  FTk.Call(['trace', 'vdelete', FName, Mode, CbName]);
  DropCommand(FTk.SplitStrings(CbName)[0]);
end;

function TVariable.TraceVInfo: TTraceInfoArray;
var
  T, One: TTkValue;
  N: Integer;
begin
  T := FTk.SplitList(FTk.Call(['trace', 'vinfo', FName]));
  Result := nil;
  SetLength(Result, Length(T.Items));
  for N := 0 to High(Result) do
  begin
    One := FTk.SplitList(T.Items[N]);
    Result[N].Modes := FTk.SplitStrings(One.Items[0]);
    Result[N].Command := One.Items[1].AsStr;
  end;
end;

function TVariable.SameAs(Other: TVariable): Boolean;
begin
  { the same variable of the same interpreter }
  Result := (Other <> nil) and (FName = Other.FName) and
    (ClassType = Other.ClassType) and (FTk = Other.FTk);
end;

function TStringVar.Get: string;
var
  V: TTkValue;
begin
  V := FTk.GlobalGetVar(FName);
  { str(value), which for a tuple is its repr }
  if V.Kind = tvTuple then
    Result := V.Repr
  else
    Result := V.AsStr;
end;

procedure TStringVar.Put(const AValue: string);
begin
  SetValue(AValue);
end;

function TIntVar.DefaultValue: TTkValue;
begin
  Result := 0;
end;

function TIntVar.Get: Int64;
var
  V: TTkValue;
begin
  V := FTk.GlobalGetVar(FName);
  try
    Result := FTk.GetInt(V);
  except
    { the text of a float is cut to an integer }
    on E: EPyError do
      if (E is EPyTypeError) or (E is ETclError) then
        Result := Trunc(FTk.GetDouble(V))
      else
        raise;
  end;
end;

procedure TIntVar.Put(AValue: Int64);
begin
  SetValue(AValue);
end;

function TDoubleVar.DefaultValue: TTkValue;
begin
  Result := 0.0;
end;

function TDoubleVar.Get: Double;
begin
  Result := FTk.GetDouble(FTk.GlobalGetVar(FName));
end;

procedure TDoubleVar.Put(AValue: Double);
begin
  SetValue(AValue);
end;

function TBooleanVar.DefaultValue: TTkValue;
begin
  Result := False;
end;

procedure TBooleanVar.SetValue(const AValue: TTkValue);
begin
  { Tcl knows more words for true and false, so it decides }
  FTk.GlobalSetVar(FName, FTk.GetBoolean(AValue));
end;

function TBooleanVar.Get: Boolean;
begin
  try
    Result := FTk.GetBoolean(FTk.GlobalGetVar(FName));
  except
    on ETclError do
      raise EPyValueError.Create('invalid literal for getboolean()');
  end;
end;

procedure TBooleanVar.Put(AValue: Boolean);
begin
  SetValue(AValue);
end;

{ ---- _VersionInfoType ---- }

function ParsePatchLevel(const Version: string): TPatchLevel;

  procedure Bad;
  begin
    raise EPyValueError.Create('invalid Tcl version ''' + Version + '''');
  end;

  function Number(const S: string; var At: Integer): Integer;
  var
    From: Integer;
  begin
    From := At;
    while (At <= Length(S)) and (S[At] in ['0'..'9']) do
      Inc(At);
    if At = From then
      Bad;
    Result := StrToInt(Copy(S, From, At - From));
  end;

var
  Place: Integer;
  Sep: Char;
begin
  { all numbers 0 }
  Result := Default(TPatchLevel);
  Place := 1;
  Result.Major := Number(Version, Place);
  if Copy(Version, Place, 1) <> '.' then
    Bad;
  Inc(Place);
  Result.Minor := Number(Version, Place);
  Sep := #0;
  if Place <= Length(Version) then
    Sep := Version[Place];
  Inc(Place);
  { a point for a release, a letter for a version before it }
  case Sep of
    '.':
      begin
        Result.ReleaseLevel := 'final';
        Result.Micro := Number(Version, Place);
      end;
    'a', 'b':
      begin
        Result.ReleaseLevel := 'alpha';
        if Sep = 'b' then
          Result.ReleaseLevel := 'beta';
        Result.Serial := Number(Version, Place);
      end;
  else
    Bad;
  end;
  { nothing may follow }
  if Place <= Length(Version) then
    Bad;
end;

function TPatchLevel.AsStr: string;
begin
  if ReleaseLevel = 'final' then
    Result := Format('%d.%d.%d', [Major, Minor, Micro])
  else
    Result := Format('%d.%d%s%d', [Major, Minor, ReleaseLevel[1], Serial]);
end;

{ ---- Misc ---- }

constructor TMisc.CreateBare;
begin
  inherited Create;
  { objects that live only as long as this widget }
  FOwned := TFPList.Create;
  { the child widgets by their names }
  FChildren := TStringList.Create;
  FChildren.CaseSensitive := True;
  { how many children of each class have been made }
  FLastChildIds := TStringList.Create;
  FLastChildIds.CaseSensitive := True;
end;

destructor TMisc.Destroy;
begin
  { the window goes with the object }
  if FAlive then
    try
      CloseWindow;
    except
      on ETclError do
        ;
    end;
  if FOwned <> nil then
    FreeOwned;
  FOwned.Free;
  FChildren.Free;
  FLastChildIds.Free;
  inherited Destroy;
end;

procedure TMisc.FreeOwned;
begin
  { each object takes itself off the list }
  while FOwned.Count > 0 do
    TObject(FOwned.Last).Free;
end;

procedure TMisc.CloseChildren;
var
  N: Integer;
begin
  for N := FChildren.Count - 1 downto 0 do
    { closing one may close others of the list }
    if N < FChildren.Count then
      { this takes the child off the list }
      TMisc(FChildren.Objects[N]).CloseWindow;
end;

function TMisc.LayoutName: string;
begin
  { a descendant may give the name of another window here }
  Result := FW;
end;

procedure TMisc.CloseWindow;
begin
  FAlive := False;
end;

procedure TMisc.ForgetChild(Child: TMisc);
var
  N: Integer;
begin
  N := FChildren.IndexOfObject(Child);
  if N >= 0 then
    FChildren.Delete(N);
end;

{ Misc.destroy }
procedure TMisc.ForgetCommands;
var
  Names: TStringArray;
  N: string;
begin
  { the list is cleared first, in case one of the commands fails }
  Names := FTclCommands;
  FTclCommands := nil;
  for N in Names do
    FTk.DeleteCommand(N);
end;

procedure TMisc.DestroyWidget;
begin
  ForgetCommands;
end;

procedure TMisc.DeleteCommand(const Name: string);
begin
  { the command of Tcl, and our note of it }
  FTk.DeleteCommand(Name);
  RemoveString(FTclCommands, Name);
end;

function TMisc.WCall(const Args: array of TTkValue): TTkValue;
begin
  { the name of the window is the command of the widget }
  Result := FTk.CallArray(TkConcat([FW], Args));
end;

function TMisc.WCallCat(const Args: array of TTkValue;
  const More: TTkValueArray): TTkValue;
begin
  Result := WCall(TkConcat(Args, More));
end;

function TMisc.TkStrictMotif(Flag: Boolean): Boolean;
begin
  Result := FTk.GetBoolean(FTk.Call(['set', 'tk_strictMotif', Flag]));
end;

procedure TMisc.TkBisque;
begin
  FTk.Call(['tk_bisque']);
end;

procedure TMisc.TkSetPalette(const Args: array of TTkValue);
begin
  FTk.CallArray(TkConcat(['tk_setPalette'],
    TkFlatten(TkTuple(Args)).Items));
end;

procedure TMisc.WaitVariable(const Name: TTkValue);
begin
  { runs the event loop until the variable changes }
  FTk.Call(['tkwait', 'variable', Name]);
end;

procedure TMisc.WaitWindow(Window: TMisc);
begin
  { without a window, this one }
  if Window = nil then
    Window := Self;
  FTk.Call(['tkwait', 'window', Window.FW]);
end;

procedure TMisc.WaitVisibility(Window: TMisc);
begin
  if Window = nil then
    Window := Self;
  FTk.Call(['tkwait', 'visibility', Window.FW]);
end;

procedure TMisc.SetVar(const Name: string; const Value: TTkValue);
begin
  FTk.SetVar(Name, Value);
end;

function TMisc.GetVar(const Name: string): TTkValue;
begin
  Result := FTk.GetVar(Name);
end;

function TMisc.GetInt(const S: TTkValue): Int64;
begin
  { a wrong text is a ValueError, as in Python }
  try
    Result := FTk.GetInt(S);
  except
    on E: ETclError do
      raise EPyValueError.Create(E.Message);
  end;
end;

function TMisc.GetDouble(const S: TTkValue): Double;
begin
  try
    Result := FTk.GetDouble(S);
  except
    on E: ETclError do
      raise EPyValueError.Create(E.Message);
  end;
end;

function TMisc.GetBoolean(const S: TTkValue): Boolean;
begin
  try
    Result := FTk.GetBoolean(S);
  except
    on ETclError do
      raise EPyValueError.Create('invalid literal for getboolean()');
  end;
end;

procedure TMisc.FocusSet;
begin
  FTk.Call(['focus', FW]);
end;

procedure TMisc.Focus;
begin
  FocusSet;
end;

procedure TMisc.FocusForce;
begin
  FTk.Call(['focus', '-force', FW]);
end;

function TMisc.WindowOrNil(const V: TTkValue): TMisc;
begin
  { Tk has both answers for no window }
  if (V.AsStr = '') or (V.AsStr = 'none') then
    Result := nil
  else
    Result := NameToWidget(V.AsStr);
end;

function TMisc.FocusGet: TMisc;
begin
  Result := WindowOrNil(FTk.Call(['focus']));
end;

function TMisc.FocusDisplayOf: TMisc;
begin
  Result := WindowOrNil(FTk.Call(['focus', '-displayof', FW]));
end;

function TMisc.FocusLastFor: TMisc;
begin
  Result := WindowOrNil(FTk.Call(['focus', '-lastfor', FW]));
end;

procedure TMisc.TkFocusFollowsMouse;
begin
  FTk.Call(['tk_focusFollowsMouse']);
end;

function TMisc.TkFocusNext: TMisc;
begin
  Result := WindowOrNil(FTk.Call(['tk_focusNext', FW]));
end;

function TMisc.TkFocusPrev: TMisc;
begin
  Result := WindowOrNil(FTk.Call(['tk_focusPrev', FW]));
end;

procedure TMisc.After(Ms: Integer);
begin
  FTk.Call(['after', Ms]);
end;

function TMisc.DoAfter(const Delay: TTkValue; const Func: TTkValue;
  const Args: array of TTkValue): string;
var
  Call: TAfterCall;
  Value: TTkValue;
begin
  if Func.Kind <> tvCallback then
    raise EPyTypeError.Create('command not callable');
  { the call deletes its command when it runs }
  Call := TAfterCall.Create;
  { keeps the object alive from here on }
  Value := MakeCallback(Call);
  Call.FFunc := Func.Intf as ITkCallback;
  Call.FArgs := TkArray(Args);
  Call.FWidget := Self;
  { a new command for this one call }
  Call.FName := RegisterFunc(Value);
  Result := FTk.Call(['after', Delay, Call.FName]).AsStr;
end;

function TMisc.After(Ms: Integer; const Func: TTkValue): string;
begin
  Result := DoAfter(Ms, Func, []);
end;

function TMisc.After(Ms: Integer; const Func: TTkValue;
  const Args: array of TTkValue): string;
begin
  Result := DoAfter(Ms, Func, Args);
end;

function TMisc.AfterIdle(const Func: TTkValue): string;
begin
  Result := DoAfter('idle', Func, []);
end;

procedure TMisc.AfterCancel(const Id: string);
var
  Data: TTkValue;
begin
  if Id = '' then
    raise EPyValueError.Create('id must be a valid identifier returned ' +
      'from after or after_idle');
  try
    { the first word of the script is our command }
    Data := FTk.Call(['after', 'info', Id]);
    DeleteCommand(FTk.SplitStrings(Data)[0]);
  except
    { it has run already }
    on ETclError do
      ;
  end;
  FTk.Call(['after', 'cancel', Id]);
end;

function TMisc.DisplayOf(ADisplay: TMisc; Given: Boolean): TTkValueArray;
begin
  { nil stands for the display of this widget }
  if Given and (ADisplay <> nil) then
    Result := TkArray(['-displayof', ADisplay])
  else
    Result := nil;
end;

procedure TMisc.Bell(ADisplay: TMisc);
begin
  FTk.CallArray(TkConcat(['bell'], DisplayOf(ADisplay, True)));
end;

{ selection_get and clipboard_get: on X11 with type UTF8_STRING first }
function GetSelected(W: TMisc; const Command: string; Cnf: TTkValue): string;
begin
  { this type keeps all characters }
  if not Cnf.HasKey('type') and (W.WindowingSystem = 'x11') then
    try
      Cnf.Put('type', 'UTF8_STRING');
      Exit(W.Tk.CallArray(TkConcat([Command, 'get'],
        W.OptionsOf(Cnf))).AsStr);
    except
      { the owner may not know this type; then ask for a text }
      on ETclError do
        Cnf.Remove('type');
    end;
  Result := W.Tk.CallArray(TkConcat([Command, 'get'],
    W.OptionsOf(Cnf))).AsStr;
end;

function TMisc.ClipboardGet(const Pairs: array of TTkValue): string;
begin
  Result := GetSelected(Self, 'clipboard', TkCnfMerge(Pairs));
end;

function TMisc.ClipboardGet: string;
begin
  Result := ClipboardGet([]);
end;

procedure TMisc.ClipboardClear;
begin
  FTk.Call(['clipboard', 'clear', '-displayof', FW]);
end;

procedure TMisc.ClipboardAppend(const S: string);
begin
  ClipboardAppend(S, []);
end;

procedure TMisc.ClipboardAppend(const S: string;
  const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
begin
  Cnf := TkCnfMerge(Pairs);
  if not Cnf.HasKey('displayof') then
    Cnf.Put('displayof', FW);
  FTk.CallArray(TkConcat(TkConcat(['clipboard', 'append'],
    { the text comes after -- as it may begin with a minus sign }
    OptionsOf(Cnf)), ['--', S]));
end;

function TMisc.GrabCurrent: TMisc;
begin
  Result := WindowOrNil(FTk.Call(['grab', 'current', FW]));
end;

procedure TMisc.GrabRelease;
begin
  FTk.Call(['grab', 'release', FW]);
end;

procedure TMisc.GrabSet;
begin
  FTk.Call(['grab', 'set', FW]);
end;

procedure TMisc.GrabSetGlobal;
begin
  FTk.Call(['grab', 'set', '-global', FW]);
end;

function TMisc.GrabStatus: string;
begin
  Result := FTk.Call(['grab', 'status', FW]).AsStr;
  { no grab at all }
  if Result = 'none' then
    Result := '';
end;

procedure TMisc.OptionAdd(const Pattern: string; const Value: TTkValue);
begin
  FTk.Call(['option', 'add', Pattern, Value]);
end;

procedure TMisc.OptionAdd(const Pattern: string;
  const Value, Priority: TTkValue);
begin
  FTk.Call(['option', 'add', Pattern, Value, Priority]);
end;

procedure TMisc.OptionClear;
begin
  FTk.Call(['option', 'clear']);
end;

function TMisc.OptionGet(const Name, AClassName: string): string;
begin
  Result := FTk.Call(['option', 'get', FW, Name, AClassName]).AsStr;
end;

procedure TMisc.OptionReadFile(const FileName: string);
begin
  FTk.Call(['option', 'readfile', FileName]);
end;

procedure TMisc.SelectionClear;
begin
  FTk.Call(['selection', 'clear', '-displayof', FW]);
end;

function TMisc.SelectionGet: string;
begin
  Result := SelectionGet([]);
end;

function TMisc.SelectionGet(const Pairs: array of TTkValue): string;
var
  Cnf: TTkValue;
begin
  Cnf := TkCnfMerge(Pairs);
  if not Cnf.HasKey('displayof') then
    Cnf.Put('displayof', FW);
  Result := GetSelected(Self, 'selection', Cnf);
end;

procedure TMisc.SelectionHandle(const Command: TTkValue;
  const Pairs: array of TTkValue);
var
  Name: string;
begin
  Name := RegisterFunc(Command);
  FTk.CallArray(TkConcat(TkConcat(['selection', 'handle'],
    { Tk calls the command for each part of the selection }
    Options(Pairs)), [FW, Name]));
end;

procedure TMisc.SelectionOwn;
begin
  SelectionOwn([]);
end;

procedure TMisc.SelectionOwn(const Pairs: array of TTkValue);
begin
  FTk.CallArray(TkConcat(TkConcat(['selection', 'own'], Options(Pairs)),
    [FW]));
end;

function TMisc.SelectionOwnGet: TMisc;
begin
  Result := WindowOrNil(FTk.Call(['selection', 'own', '-displayof', FW]));
end;

function TMisc.SendTo(const Interp, Cmd: string;
  const Args: array of TTkValue): TTkValue;
begin
  Result := FTk.CallArray(TkConcat(['send', Interp, Cmd], Args));
end;

procedure TMisc.Lower(BelowThis: TMisc);
begin
  { nil ends the arguments, so the widget goes below all others }
  FTk.Call(['lower', FW, BelowThis]);
end;

procedure TMisc.TkRaise(AboveThis: TMisc);
begin
  FTk.Call(['raise', FW, AboveThis]);
end;

procedure TMisc.Lift(AboveThis: TMisc);
begin
  TkRaise(AboveThis);
end;

function TMisc.InfoPatchLevel: TPatchLevel;
begin
  Result := ParsePatchLevel(FTk.Call(['info', 'patchlevel']).AsStr);
end;

{ ---- Misc: winfo ---- }

function TMisc.WinfoText(const What: string): string;
begin
  Result := FTk.Call(['winfo', What, FW]).AsStr;
end;

function TMisc.WinfoInt(const What: string): Integer;
begin
  Result := FTk.GetInt(FTk.Call(['winfo', What, FW]));
end;

{ int(x, 0) }
function HexInt(const S: string): Int64;
begin
  { X11 numbers come as hexadecimal text }
  if Copy(S, 1, 2) = '0x' then
    Result := StrToInt64('$' + Copy(S, 3, Length(S)))
  else
    Result := StrToInt64(S);
end;

function HexText(Id: Int64): string;
begin
  Result := '0x' + LowerCase(IntToHex(Id, 1));
end;

function TMisc.WinfoAtom(const Name: string): Int64;
begin
  Result := FTk.GetInt(FTk.Call(['winfo', 'atom', Name]));
end;

function TMisc.WinfoAtomName(Id: Int64): string;
begin
  Result := FTk.Call(['winfo', 'atomname', Id]).AsStr;
end;

function TMisc.WinfoCells: Integer;
begin
  Result := WinfoInt('cells');
end;

function TMisc.WinfoChildren: TMiscArray;
var
  Name: string;
begin
  Result := nil;
  for Name in FTk.SplitStrings(FTk.Call(['winfo', 'children', FW])) do
    try
      { one more place, taken back if there is no such widget here }
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := NameToWidget(Name);
    except
      { a window that Tk made itself }
      on EPyKeyError do
        SetLength(Result, Length(Result) - 1);
    end;
end;

function TMisc.WinfoClass: string;
begin
  Result := WinfoText('class');
end;

function TMisc.WinfoColormapFull: Boolean;
begin
  Result := FTk.GetBoolean(FTk.Call(['winfo', 'colormapfull', FW]));
end;

function TMisc.WinfoContaining(RootX, RootY: Integer): TMisc;
begin
  Result := WindowOrNil(FTk.Call(['winfo', 'containing', RootX, RootY]));
end;

function TMisc.WinfoDepth: Integer;
begin
  Result := WinfoInt('depth');
end;

function TMisc.WinfoExists: Boolean;
begin
  Result := WinfoInt('exists') <> 0;
end;

function TMisc.WinfoFPixels(const Number: TTkValue): Double;
begin
  Result := FTk.GetDouble(FTk.Call(['winfo', 'fpixels', FW, Number]));
end;

function TMisc.WinfoGeometry: string;
begin
  Result := WinfoText('geometry');
end;

function TMisc.WinfoHeight: Integer;
begin
  Result := WinfoInt('height');
end;

function TMisc.WinfoId: Int64;
begin
  { the number has 0x in front }
  Result := HexInt(WinfoText('id'));
end;

function TMisc.WinfoInterps: TStringArray;
begin
  Result := FTk.SplitStrings(FTk.Call(['winfo', 'interps']));
end;

function TMisc.WinfoIsMapped: Boolean;
begin
  Result := WinfoInt('ismapped') <> 0;
end;

function TMisc.WinfoManager: string;
begin
  Result := WinfoText('manager');
end;

function TMisc.WinfoName: string;
begin
  Result := WinfoText('name');
end;

function TMisc.WinfoParent: string;
begin
  Result := WinfoText('parent');
end;

function TMisc.WinfoPathName(Id: Int64): string;
begin
  { Tk wants the number in this form }
  Result := FTk.Call(['winfo', 'pathname', HexText(Id)]).AsStr;
end;

function TMisc.WinfoPixels(const Number: TTkValue): Integer;
begin
  Result := FTk.GetInt(FTk.Call(['winfo', 'pixels', FW, Number]));
end;

function TMisc.WinfoPointerX: Integer;
begin
  Result := WinfoInt('pointerx');
end;

function TMisc.WinfoPointerXY: TIntArray;
begin
  Result := GetInts(FTk.Call(['winfo', 'pointerxy', FW]));
end;

function TMisc.WinfoPointerY: Integer;
begin
  Result := WinfoInt('pointery');
end;

function TMisc.WinfoReqHeight: Integer;
begin
  Result := WinfoInt('reqheight');
end;

function TMisc.WinfoReqWidth: Integer;
begin
  Result := WinfoInt('reqwidth');
end;

function TMisc.WinfoRgb(const Color: string): TIntArray;
begin
  Result := GetInts(FTk.Call(['winfo', 'rgb', FW, Color]));
end;

function TMisc.WinfoRootX: Integer;
begin
  Result := WinfoInt('rootx');
end;

function TMisc.WinfoRootY: Integer;
begin
  Result := WinfoInt('rooty');
end;

function TMisc.WinfoScreen: string;
begin
  Result := WinfoText('screen');
end;

function TMisc.WinfoScreenCells: Integer;
begin
  Result := WinfoInt('screencells');
end;

function TMisc.WinfoScreenDepth: Integer;
begin
  Result := WinfoInt('screendepth');
end;

function TMisc.WinfoScreenHeight: Integer;
begin
  Result := WinfoInt('screenheight');
end;

function TMisc.WinfoScreenMMHeight: Integer;
begin
  Result := WinfoInt('screenmmheight');
end;

function TMisc.WinfoScreenMMWidth: Integer;
begin
  Result := WinfoInt('screenmmwidth');
end;

function TMisc.WinfoScreenVisual: string;
begin
  Result := WinfoText('screenvisual');
end;

function TMisc.WinfoScreenWidth: Integer;
begin
  Result := WinfoInt('screenwidth');
end;

function TMisc.WinfoServer: string;
begin
  Result := WinfoText('server');
end;

function TMisc.WinfoToplevel: TMisc;
begin
  Result := NameToWidget(WinfoText('toplevel'));
end;

function TMisc.WinfoViewable: Boolean;
begin
  Result := WinfoInt('viewable') <> 0;
end;

function TMisc.WinfoVisual: string;
begin
  Result := WinfoText('visual');
end;

function TMisc.WinfoVisualId: string;
begin
  Result := WinfoText('visualid');
end;

function TMisc.WinfoVisualsAvailable(IncludeIds: Boolean): TTkValue;
var
  Data, One: TTkValue;
  N, M: Integer;
begin
  { with the numbers of the visuals, if asked for }
  if IncludeIds then
    Data := FTk.Call(['winfo', 'visualsavailable', FW, 'includeids'])
  else
    Data := FTk.Call(['winfo', 'visualsavailable', FW]);
  Result := FTk.SplitList(Data);
  for N := 0 to High(Result.Items) do
  begin
    One := FTk.SplitList(Result.Items[N]);
    { the first part is the name of the class }
    for M := 1 to High(One.Items) do
      One.Items[M] := HexInt(One.Items[M].AsStr);
    Result.Items[N] := One;
  end;
end;

function TMisc.WinfoVRootHeight: Integer;
begin
  Result := WinfoInt('vrootheight');
end;

function TMisc.WinfoVRootWidth: Integer;
begin
  Result := WinfoInt('vrootwidth');
end;

function TMisc.WinfoVRootX: Integer;
begin
  Result := WinfoInt('vrootx');
end;

function TMisc.WinfoVRootY: Integer;
begin
  Result := WinfoInt('vrooty');
end;

function TMisc.WinfoWidth: Integer;
begin
  Result := WinfoInt('width');
end;

function TMisc.WinfoX: Integer;
begin
  Result := WinfoInt('x');
end;

function TMisc.WinfoY: Integer;
begin
  Result := WinfoInt('y');
end;

{ ---- Misc: events ---- }

procedure TMisc.Update;
begin
  FTk.Call(['update']);
end;

procedure TMisc.UpdateIdleTasks;
begin
  FTk.Call(['update', 'idletasks']);
end;

function TMisc.BindTags: TStringArray;
begin
  Result := FTk.SplitStrings(FTk.Call(['bindtags', FW]));
end;

procedure TMisc.BindTags(const Tags: TStringArray);
begin
  FTk.Call(['bindtags', FW, Tags]);
end;

function TMisc.DoBind(const What: array of TTkValue;
  const Sequence: string; const Func: TTkValue; Add: Boolean;
  NeedCleanup: Boolean): TTkValue;
var
  FuncId, Cmd: string;
begin
  { a Tcl script takes the place of a function }
  if Func.Kind = tvStr then
  begin
    FTk.CallArray(TkConcat(What, [Sequence, Func]));
    Result := TkNone;
  end
  { a handler of the program }
  else if not Func.IsNone then
  begin
    { the function gets the fields of the event as arguments }
    FuncId := RegisterFunc(Func, True, NeedCleanup);
    { the answer break stops the other bindings of this event }
    Cmd := 'if {"[' + FuncId + ' ' + EVENT_FORMAT + ']" == "break"} break' +
      #10;
    if Add then
      { keep the bindings that are there already }
      Cmd := '+' + Cmd;
    FTk.CallArray(TkConcat(What, [Sequence, Cmd]));
    Result := FuncId;
  end
  { only a question: the script, or the list of all sequences }
  else if Sequence <> '' then
    Result := FTk.CallArray(TkConcat(What, [Sequence]))
  else
    Result := FTk.SplitList(FTk.CallArray(TkArray(What)));
end;

procedure TMisc.DoUnbind(const What: array of TTkValue;
  const FuncId: string);
var
  Line, Keep, Prefix: string;
  Lines: TStringArray;
  First: Boolean;
begin
  { without a name, remove all handlers of the sequence }
  if FuncId = '' then
  begin
    FTk.CallArray(TkConcat(What, ['']));
    Exit;
  end;
  { one handler is one line of the script }
  Lines := FTk.CallArray(TkArray(What)).AsStr.Split([#10]);
  Prefix := 'if {"[' + FuncId + ' ';
  Keep := '';
  First := True;
  for Line in Lines do
    { leave out the line that calls this function }
    if Copy(Line, 1, Length(Prefix)) <> Prefix then
    begin
      if not First then
        Keep := Keep + #10;
      Keep := Keep + Line;
      First := False;
    end;
  { only line ends are left }
  if Trim(Keep) = '' then
    Keep := '';
  FTk.CallArray(TkConcat(What, [Keep]));
  DeleteCommand(FuncId);
end;

function TMisc.Bind(const Sequence: string; const Func: TTkValue;
  Add: Boolean): string;
begin
  Result := DoBind(['bind', FW], Sequence, Func, Add).AsStr;
end;

function TMisc.Bind(const Sequence: string): string;
begin
  Result := DoBind(['bind', FW], Sequence, TkNone, False).AsStr;
end;

function TMisc.Bind: TStringArray;
begin
  Result := FTk.SplitStrings(FTk.Call(['bind', FW]));
end;

procedure TMisc.Unbind(const Sequence, FuncId: string);
begin
  DoUnbind(['bind', FW, Sequence], FuncId);
end;

function TMisc.BindAll(const Sequence: string; const Func: TTkValue;
  Add: Boolean): string;
begin
  { the root is the owner, as the binding outlives this widget }
  Result := Root.DoBind(['bind', 'all'], Sequence, Func, Add).AsStr;
end;

procedure TMisc.UnbindAll(const Sequence: string);
begin
  Root.DoUnbind(['bind', 'all', Sequence], '');
end;

function TMisc.BindClass(const AClassName, Sequence: string;
  const Func: TTkValue; Add: Boolean): string;
begin
  Result := Root.DoBind(['bind', AClassName], Sequence, Func, Add).AsStr;
end;

procedure TMisc.UnbindClass(const AClassName, Sequence: string);
begin
  Root.DoUnbind(['bind', AClassName, Sequence], '');
end;

procedure TMisc.MainLoop(N: Integer);
begin
  FTk.MainLoop(N);
end;

procedure TMisc.Quit;
begin
  FTk.Quit;
end;

procedure TMisc.EventAdd(const VirtualEvent: string;
  const Sequences: array of string);
var
  Args: TTkValueArray;
  N: Integer;
begin
  Args := TkArray(['event', 'add', VirtualEvent]);
  for N := 0 to High(Sequences) do
    Args := TkConcat(Args, [Sequences[N]]);
  FTk.CallArray(Args);
end;

procedure TMisc.EventDelete(const VirtualEvent: string;
  const Sequences: array of string);
var
  Args: TTkValueArray;
  N: Integer;
begin
  Args := TkArray(['event', 'delete', VirtualEvent]);
  for N := 0 to High(Sequences) do
    Args := TkConcat(Args, [Sequences[N]]);
  FTk.CallArray(Args);
end;

procedure TMisc.EventGenerate(const Sequence: string);
begin
  EventGenerate(Sequence, []);
end;

procedure TMisc.EventGenerate(const Sequence: string;
  const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
  Args: TTkValueArray;
  N: Integer;
begin
  Cnf := TkCnfMerge(Pairs);
  Args := TkArray(['event', 'generate', FW, Sequence]);
  for N := 0 to Cnf.Count - 1 do
    { the fields of the event as texts }
    Args := TkConcat(Args, ['-' + Cnf.KeyAt(N), Cnf.ValueAt(N).AsStr]);
  FTk.CallArray(Args);
end;

function TMisc.EventInfo(const VirtualEvent: string): TStringArray;
begin
  if VirtualEvent = '' then
    Result := FTk.SplitStrings(FTk.Call(['event', 'info']))
  else
    Result := FTk.SplitStrings(FTk.Call(['event', 'info', VirtualEvent]));
end;

function TMisc.ImageNames: TStringArray;
begin
  Result := FTk.SplitStrings(FTk.Call(['image', 'names']));
end;

function TMisc.ImageTypes: TStringArray;
begin
  Result := FTk.SplitStrings(FTk.Call(['image', 'types']));
end;

{ ---- Misc: options and names ---- }

function TMisc.GetInts(const V: TTkValue): TIntArray;
var
  T: TTkValue;
  N: Integer;
begin
  Result := nil;
  { an empty text or none: no numbers }
  if (V.Kind <> tvObj) and not V.AsBool then
    Exit;
  T := FTk.SplitList(V);
  SetLength(Result, Length(T.Items));
  for N := 0 to High(Result) do
    Result[N] := FTk.GetInt(T.Items[N]);
end;

function TMisc.GetDoubles(const V: TTkValue): TDoubleArray;
var
  T: TTkValue;
  N: Integer;
begin
  Result := nil;
  if (V.Kind <> tvObj) and not V.AsBool then
    Exit;
  T := FTk.SplitList(V);
  SetLength(Result, Length(T.Items));
  for N := 0 to High(Result) do
    Result[N] := FTk.GetDouble(T.Items[N]);
end;

function TMisc.WindowingSystem: string;
var
  R: TTk;
begin
  { the answer never changes, so it is asked for only once }
  R := Root;
  if R.FWindowingSystem = '' then
    R.FWindowingSystem := FTk.Call(['tk', 'windowingsystem']).AsStr;
  Result := R.FWindowingSystem;
end;

{ An item of a tuple as _options joins it; False: the tuple stays one. }
function JoinItem(const Item: TTkValue; out Text: string): Boolean;
begin
  Result := True;
  Text := '';
  case Item.Kind of
    tvInt, tvBool, tvBigInt:
      Text := Item.AsStr;
    tvStr:
      Text := TkStringify(Item);
  { a float or an object: Tcl has to convert it }
  else
    Result := False;
  end;
end;

function TMisc.OptionsOf(const Cnf: TTkValue): TTkValueArray;
var
  N, M, Used: Integer;
  Key, Joined, Part: string;
  V: TTkValue;
  Whole: Boolean;
begin
  Result := nil;
  SetLength(Result, 2 * Cnf.Count);
  Used := 0;
  for N := 0 to Cnf.Count - 1 do
  begin
    V := Cnf.ValueAt(N);
    { None leaves the option as it is }
    if V.IsNone then
      Continue;
    Key := Cnf.KeyAt(N);
    { class_ and from_ stand for words that Python reserves }
    if (Key <> '') and (Key[Length(Key)] = '_') then
      SetLength(Key, Length(Key) - 1);
    { a function becomes a Tcl command }
    if V.Kind = tvCallback then
      V := RegisterFunc(V)
    { a simple list goes as text, in the form that Tk expects }
    else if V.Kind = tvTuple then
    begin
      Joined := '';
      Whole := True;
      for M := 0 to High(V.Items) do
      begin
        if not JoinItem(V.Items[M], Part) then
        begin
          Whole := False;
          Break;
        end;
        if M > 0 then
          Joined := Joined + ' ';
        Joined := Joined + Part;
      end;
      if Whole then
        V := Joined;
    end;
    Result[Used] := '-' + Key;
    Result[Used + 1] := V;
    Inc(Used, 2);
  end;
  { less if some options were left out }
  SetLength(Result, Used);
end;

function TMisc.Options(const Pairs: array of TTkValue): TTkValueArray;
begin
  Result := OptionsOf(TkCnfMerge(Pairs));
end;

function TMisc.NameToWidget(const Name: string): TMisc;
var
  Parts: TStringArray;
  N, Place: Integer;
begin
  Parts := Name.Split(['.']);
  Result := Self;
  N := 0;
  { a path that starts with a point begins at the root }
  if (Parts = nil) or (Parts[0] = '') then
  begin
    Result := Root;
    { the empty part before the point }
    N := 1;
  end;
  while N <= High(Parts) do
  begin
    { the name of the root itself has two empty parts }
    if Parts[N] = '' then
      Break;
    Place := Result.FChildren.IndexOf(Parts[N]);
    if Place < 0 then
      raise EPyKeyError.Create('''' + Parts[N] + '''');
    Result := TMisc(Result.FChildren.Objects[Place]);
    Inc(N);
  end;
end;

function TMisc.RegisterFunc(const Func: TTkValue; Subst: Boolean;
  NeedCleanup: Boolean): string;
begin
  if Func.Kind <> tvCallback then
    raise EPyTypeError.Create('command not callable');
  Result := NewCommandName;
  FTk.CreateCommand(Result, MakeCallback(TCallWrapper.Create(
    Func.Intf as ITkCallback, Subst, Root)));
  if NeedCleanup then
    { deleted together with the widget }
    AddString(FTclCommands, Result);
end;

function TMisc.Root: TTk;
var
  W: TMisc;
begin
  W := Self;
  { up to the window without a master }
  while W.FMaster <> nil do
    W := W.FMaster;
  Result := W as TTk;
end;

{ (x[0][1:],) + x[1:] }
function WithoutMinus(const X: TTkValue): TTkValue;
begin
  Result := X;
  { the copy keeps the list of the caller as it is }
  Result.Items := Copy(X.Items);
  Result.Items[0] := Copy(X.Items[0].AsStr, 2, MaxInt);
end;

function TMisc.GetConfigure(const Cmd: array of TTkValue): TTkValue;
var
  All, X: TTkValue;
  N: Integer;
begin
  { a list for each option: name, database name, class, default, value }
  All := FTk.SplitList(FTk.CallArray(TkArray(Cmd)));
  Result := MakeValue(tvDict);
  for N := 0 to High(All.Items) do
  begin
    X := WithoutMinus(FTk.SplitList(All.Items[N]));
    { by the name of the option without the minus sign }
    Result.Put(X.Items[0].AsStr, X);
  end;
end;

function TMisc.GetConfigure1(const Cmd: array of TTkValue;
  const Option: string): TTkValue;
begin
  { the same for one option }
  Result := WithoutMinus(FTk.SplitList(FTk.CallArray(TkConcat(Cmd,
    ['-' + Option]))));
end;

function TMisc.DoConfigure(const Cmd: array of TTkValue;
  const Pairs: array of TTkValue): TTkValue;
var
  Full: TTkValueArray;
begin
  Full := TkConcat([FW], Cmd);
  { without options, all of them are asked for }
  if Length(Pairs) = 0 then
    Exit(GetConfigure(Full));
  { one name alone asks for this option }
  if (Length(Pairs) = 1) and (Pairs[0].Kind = tvStr) then
    Exit(GetConfigure1(Full, Pairs[0].S));
  { otherwise set the options }
  FTk.CallArray(TkConcat(Full, Options(Pairs)));
  Result := TkNone;
end;

procedure TMisc.Configure(const Pairs: array of TTkValue);
begin
  { nothing to set }
  if Length(Pairs) > 0 then
    FTk.CallArray(TkConcat([FW, 'configure'], Options(Pairs)));
end;

procedure TMisc.Config(const Pairs: array of TTkValue);
begin
  Configure(Pairs);
end;

function TMisc.Configure: TTkValue;
begin
  Result := GetConfigure([FW, 'configure']);
end;

function TMisc.Configure(const Option: string): TTkValue;
begin
  Result := GetConfigure1([FW, 'configure'], Option);
end;

function TMisc.CGet(const Key: string): TTkValue;
begin
  Result := FTk.Call([FW, 'cget', '-' + Key]);
end;

function TMisc.GetItem(const Key: string): TTkValue;
begin
  Result := CGet(Key);
end;

procedure TMisc.SetItem(const Key: string; const Value: TTkValue);
begin
  Configure([Key, Value]);
end;

function TMisc.Keys: TStringArray;
var
  All: TTkValue;
  N: Integer;
begin
  All := FTk.SplitList(FTk.Call([FW, 'configure']));
  Result := nil;
  SetLength(Result, Length(All.Items));
  for N := 0 to High(Result) do
    { the first part is the name with a minus sign }
    Result[N] := Copy(FTk.SplitStrings(All.Items[N])[0], 2, MaxInt);
end;

function TMisc.TclName: string;
begin
  Result := FW;
end;

function TMisc.WidgetRepr: string;
begin
  Result := '<' + UnitName + '.' + ClassName + ' object ' + FW + '>';
end;

{ ---- Misc: pack, place and grid ---- }

function TMisc.PackPropagate: Boolean;
begin
  Result := FTk.GetBoolean(FTk.Call(['pack', 'propagate', LayoutName]));
end;

procedure TMisc.PackPropagate(Flag: Boolean);
begin
  FTk.Call(['pack', 'propagate', LayoutName, Flag]);
end;

function TMisc.WindowList(const V: TTkValue): TMiscArray;
var
  Names: TStringArray;
  N: Integer;
begin
  Names := FTk.SplitStrings(V);
  Result := nil;
  SetLength(Result, Length(Names));
  for N := 0 to High(Names) do
    { fails for a window that is not from this program }
    Result[N] := NameToWidget(Names[N]);
end;

function TMisc.Slaves(const Manager: string): TMiscArray;
begin
  Result := WindowList(FTk.Call([Manager, 'slaves', LayoutName]));
end;

function TMisc.PackSlaves: TMiscArray;
begin
  Result := Slaves('pack');
end;

function TMisc.PlaceSlaves: TMiscArray;
begin
  Result := Slaves('place');
end;

procedure TMisc.GridAnchor(const Anchor: string);
begin
  FTk.Call(['grid', 'anchor', LayoutName, Anchor]);
end;

function TMisc.GridBBox: TIntArray;
begin
  Result := GetInts(FTk.Call(['grid', 'bbox', LayoutName]));
end;

function TMisc.GridBBox(Column, Row: Integer): TIntArray;
begin
  Result := GetInts(FTk.Call(['grid', 'bbox', LayoutName, Column, Row]));
end;

function TMisc.GridBBox(Column, Row, Col2, Row2: Integer): TIntArray;
begin
  Result := GetInts(FTk.Call(['grid', 'bbox', LayoutName, Column, Row, Col2,
    Row2]));
end;

{ _gridconvvalue }
function GridValue(Tk: TTkApp; const V: TTkValue): TTkValue;
var
  S: string;
begin
  Result := V;
  { Tcl has given it a type already }
  if not (V.Kind in [tvStr, tvObj]) then
    Exit;
  S := V.AsStr;
  if S = '' then
    Exit(TkNone);
  try
    { with a point it is a float }
    if Pos('.', S) > 0 then
      Result := Tk.GetDouble(S)
    else
      Result := Tk.GetInt(S);
  except
    on ETclError do
      { a size with a unit, such as 2c, stays a text }
      Result := V;
  end;
end;

function TMisc.GridConfigureLine(const Command: string;
  const Index: TTkValue; const Pairs: array of TTkValue): TTkValue;
var
  Key: string;
  N: Integer;
  Opts: TTkValueArray;
begin
  { asks for all options of the row or column }
  if Length(Pairs) = 0 then
  begin
    Result := TkSplitDict(FTk, FTk.Call(['grid', Command, LayoutName,
      Index]));
    for N := 0 to Result.Count - 1 do
      Result.Items[2 * N + 1] := GridValue(FTk, Result.ValueAt(N));
    Exit;
  end;
  { asks for one option }
  if (Length(Pairs) = 1) and (Pairs[0].Kind = tvStr) then
  begin
    Key := Pairs[0].S;
    if (Key <> '') and (Key[Length(Key)] = '_') then
      SetLength(Key, Length(Key) - 1);
    if Copy(Key, 1, 1) <> '-' then
      Key := '-' + Key;
    Exit(GridValue(FTk, FTk.Call(['grid', Command, LayoutName, Index, Key])));
  end;
  { sets the options }
  Opts := Options(Pairs);
  FTk.CallArray(TkConcat(['grid', Command, LayoutName, Index], Opts));
  Result := TkNone;
end;

function TMisc.GridColumnConfigure(const Index: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := GridConfigureLine('columnconfigure', Index, Pairs);
end;

procedure TMisc.ColumnConfigure(const Index: TTkValue;
  const Pairs: array of TTkValue);
begin
  GridConfigureLine('columnconfigure', Index, Pairs);
end;

function TMisc.GridRowConfigure(const Index: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := GridConfigureLine('rowconfigure', Index, Pairs);
end;

procedure TMisc.RowConfigure(const Index: TTkValue;
  const Pairs: array of TTkValue);
begin
  GridConfigureLine('rowconfigure', Index, Pairs);
end;

function TMisc.GridLocation(const X, Y: TTkValue): TIntArray;
begin
  Result := GetInts(FTk.Call(['grid', 'location', LayoutName, X, Y]));
end;

function TMisc.GridPropagate: Boolean;
begin
  Result := FTk.GetBoolean(FTk.Call(['grid', 'propagate', LayoutName]));
end;

procedure TMisc.GridPropagate(Flag: Boolean);
begin
  FTk.Call(['grid', 'propagate', LayoutName, Flag]);
end;

function TMisc.GridSize: TIntArray;
begin
  Result := GetInts(FTk.Call(['grid', 'size', LayoutName]));
end;

function TMisc.GridSlaves(Row, Column: Integer): TMiscArray;
var
  Args: TTkValueArray;
begin
  Args := TkArray(['grid', 'slaves', LayoutName]);
  { only the widgets of this row or column }
  if Row >= 0 then
    Args := TkConcat(Args, ['-row', Row]);
  if Column >= 0 then
    Args := TkConcat(Args, ['-column', Column]);
  Result := WindowList(FTk.CallArray(Args));
end;

function TMisc.InfoDict(const Manager: string): TTkValue;
begin
  Result := TkSplitDict(FTk, FTk.Call([Manager, 'info', LayoutName]));
  if Result.HasKey('in') then
    { the widget and not its name }
    Result.Put('in', NameToWidget(Result['in'].AsStr));
end;

{ ---- BaseWidget ---- }

procedure TBaseWidget.Setup(AMaster: TMisc; var Cnf: TTkValue);
var
  Count, Place: Integer;
begin
  { without a master, the default root is taken }
  if AMaster = nil then
    AMaster := GetDefaultRoot;
  FMaster := AMaster;
  FTk := AMaster.FTk;
  { the master frees this widget }
  SetOwner(AMaster);
  { the name is no option of Tk }
  if Cnf.HasKey('name') then
  begin
    FName := Cnf['name'].AsStr;
    Cnf.Remove('name');
  end;
  { a name from the class, such as !button2 }
  if FName = '' then
  begin
    { without the T that Pascal classes begin with }
    FName := LowerCase(ClassName);
    if FName[1] = 't' then
      System.Delete(FName, 1, 1);
    { a class Entry2 must not give the name of the second Entry }
    if FName[Length(FName)] in ['0'..'9'] then
      FName := FName + '!';
    Place := AMaster.FLastChildIds.IndexOf(FName);
    if Place < 0 then
      Place := AMaster.FLastChildIds.Add(FName);
    { the number is kept where the object would be }
    Count := PtrInt(AMaster.FLastChildIds.Objects[Place]) + 1;
    AMaster.FLastChildIds.Objects[Place] := TObject(PtrInt(Count));
    { the first one has no number }
    if Count = 1 then
      FName := '!' + FName
    else
      FName := '!' + FName + IntToStr(Count);
  end;
  { the root has the name . already }
  if AMaster.FW = '.' then
    FW := '.' + FName
  else
    FW := AMaster.FW + '.' + FName;
  { a widget with the same name is replaced }
  Place := AMaster.FChildren.IndexOf(FName);
  if Place >= 0 then
    TMisc(AMaster.FChildren.Objects[Place]).DestroyWidget;
  AMaster.FChildren.AddObject(FName, Self);
end;

procedure TBaseWidget.BuildExtra(AMaster: TMisc; const AWidgetName: string;
  Cnf: TTkValue; const Extra: TTkValueArray);
const
  MANAGERS: array[0..2] of string = ('Pack', 'Place', 'Grid');
var
  Classes: TTkValue;
  N: Integer;
begin
  FWidgetName := AWidgetName;
  Setup(AMaster, Cnf);
  { the options that are classes, for after the creation }
  Classes := TkDict([]);
  for N := 0 to Cnf.Count - 1 do
    if IndexStr(Cnf.KeyAt(N), MANAGERS) >= 0 then
      Classes.Put(Cnf.KeyAt(N), Cnf.ValueAt(N));
  for N := 0 to Classes.Count - 1 do
    Cnf.Remove(Classes.KeyAt(N));
  { before the call, so that an error still cleans up }
  FAlive := True;
  { Extra are options that only work at the creation }
  FTk.CallArray(TkConcat(TkConcat([AWidgetName, FW], Extra),
    OptionsOf(Cnf)));
  for N := 0 to Classes.Count - 1 do
    FTk.CallArray(TkConcat([LowerCase(Classes.KeyAt(N)), 'configure', FW],
      OptionsOf(Classes.ValueAt(N))));
end;

constructor TBaseWidget.CreateAttached(AMaster: TMisc; const AName: string;
  OwnsWindow: Boolean);
var
  Cnf: TTkValue;
begin
  CreateBare;
  FBorrowed := not OwnsWindow;
  Cnf := TkDict(['name', AName]);
  Setup(AMaster, Cnf);
  FAlive := True;
end;

procedure TBaseWidget.Build(AMaster: TMisc; const AWidgetName: string;
  const Pairs: array of TTkValue);
begin
  BuildExtra(AMaster, AWidgetName, TkCnfMerge(Pairs), nil);
end;

procedure TBaseWidget.CloseWindow;
begin
  if not FAlive then
    Exit;
  { the children go before their master }
  CloseChildren;
  if not FBorrowed then
    FTk.Call(['destroy', FW]);
  if FMaster <> nil then
    FMaster.ForgetChild(Self);
  { no event can call them any more }
  ForgetCommands;
  inherited CloseWindow;
end;

procedure TBaseWidget.DestroyWidget;
var
  N: Integer;
begin
  { the first child first, as in Python }
  while FChildren.Count > 0 do
  begin
    N := FChildren.Count;
    TMisc(FChildren.Objects[0]).DestroyWidget;
    { a child that did not close (an override without inherited) }
    if FChildren.Count = N then
      TMisc(FChildren.Objects[0]).CloseWindow;
  end;
  CloseWindow;
end;

{ ---- Wm ---- }

{ self.tk.call('wm', Args[0], self._w, *Args[1:]) }
function TWm.WmCall(const Args: array of TTkValue): TTkValue;
var
  Full: TTkValueArray;
  N: Integer;
begin
  Full := nil;
  SetLength(Full, Length(Args) + 2);
  Full[0] := 'wm';
  Full[1] := Args[0];
  Full[2] := FW;
  { the arguments behind the name of the window }
  for N := 1 to High(Args) do
    Full[N + 2] := Args[N];
  Result := FTk.CallArray(Full);
end;

function TWm.Aspect: TIntArray;
begin
  Result := GetInts(WmCall(['aspect']));
end;

procedure TWm.Aspect(MinNumer, MinDenom, MaxNumer, MaxDenom: Integer);
begin
  WmCall(['aspect', MinNumer, MinDenom, MaxNumer, MaxDenom]);
end;

function TWm.Attributes(const Args: array of TTkValue): TTkValue;
begin
  Result := WmCall(TkConcat(['attributes'], Args));
end;

function TWm.Client(const AName: string): string;
begin
  Result := WmCall(['client', AName]).AsStr;
end;

procedure TWm.ColormapWindows(const Windows: array of TMisc);
var
  List: TTkValueArray;
  N: Integer;
begin
  List := nil;
  SetLength(List, Length(Windows));
  for N := 0 to High(Windows) do
    List[N] := Windows[N];
  WmCall(['colormapwindows', TkTuple(List)]);
end;

procedure TWm.WmCommand(const Value: string);
begin
  WmCall(['command', Value]);
end;

procedure TWm.Deiconify;
begin
  WmCall(['deiconify']);
end;

function TWm.FocusModel(const Model: string): string;
begin
  if Model = '' then
    Result := WmCall(['focusmodel']).AsStr
  else
    Result := WmCall(['focusmodel', Model]).AsStr;
end;

procedure TWm.WmForget(Window: TMisc);
begin
  FTk.Call(['wm', 'forget', Window]);
end;

function TWm.Frame: string;
begin
  Result := WmCall(['frame']).AsStr;
end;

function TWm.Geometry: string;
begin
  Result := WmCall(['geometry']).AsStr;
end;

procedure TWm.Geometry(const NewGeometry: string);
begin
  WmCall(['geometry', NewGeometry]);
end;

function TWm.WmGrid: TIntArray;
begin
  Result := GetInts(WmCall(['grid']));
end;

procedure TWm.WmGrid(BaseWidth, BaseHeight, WidthInc, HeightInc: Integer);
begin
  WmCall(['grid', BaseWidth, BaseHeight, WidthInc, HeightInc]);
end;

function TWm.Group(PathName: TMisc): string;
begin
  Result := WmCall(['group', PathName]).AsStr;
end;

procedure TWm.IconBitmap(const Bitmap, Default: string);
begin
  { for all windows, or for this one }
  if Default <> '' then
    WmCall(['iconbitmap', '-default', Default])
  else
    WmCall(['iconbitmap', Bitmap]);
end;

procedure TWm.Iconify;
begin
  WmCall(['iconify']);
end;

procedure TWm.IconMask(const Bitmap: string);
begin
  WmCall(['iconmask', Bitmap]);
end;

function TWm.IconName: string;
begin
  Result := WmCall(['iconname']).AsStr;
end;

procedure TWm.IconName(const NewName: string);
begin
  WmCall(['iconname', NewName]);
end;

procedure TWm.IconPhoto(Default: Boolean; const Images: array of TTkValue);
begin
  { also for windows that come later }
  if Default then
    WmCall(TkConcat(['iconphoto', '-default'], Images))
  else
    WmCall(TkConcat(['iconphoto'], Images));
end;

procedure TWm.IconPosition(X, Y: Integer);
begin
  WmCall(['iconposition', X, Y]);
end;

procedure TWm.IconWindow(PathName: TMisc);
begin
  WmCall(['iconwindow', PathName]);
end;

procedure TWm.Manage(Widget: TMisc);
begin
  FTk.Call(['wm', 'manage', Widget]);
end;

function TWm.MaxSize: TIntArray;
begin
  Result := GetInts(WmCall(['maxsize']));
end;

procedure TWm.MaxSize(Width, Height: Integer);
begin
  WmCall(['maxsize', Width, Height]);
end;

function TWm.MinSize: TIntArray;
begin
  Result := GetInts(WmCall(['minsize']));
end;

procedure TWm.MinSize(Width, Height: Integer);
begin
  WmCall(['minsize', Width, Height]);
end;

function TWm.OverrideRedirect: Boolean;
begin
  Result := FTk.GetBoolean(WmCall(['overrideredirect']));
end;

procedure TWm.OverrideRedirect(Flag: Boolean);
begin
  WmCall(['overrideredirect', Flag]);
end;

function TWm.PositionFrom(const Who: string): string;
begin
  if Who = '' then
    Result := WmCall(['positionfrom']).AsStr
  else
    Result := WmCall(['positionfrom', Who]).AsStr;
end;

procedure TWm.Protocol(const AName: string; const Func: TTkValue);
begin
  { a Tcl script is taken as it is }
  if Func.Kind = tvCallback then
    WmCall(['protocol', AName, RegisterFunc(Func)])
  else
    WmCall(['protocol', AName, Func]);
end;

function TWm.Protocol(const AName: string): string;
begin
  Result := WmCall(['protocol', AName]).AsStr;
end;

procedure TWm.Resizable(Width, Height: Boolean);
begin
  WmCall(['resizable', Width, Height]);
end;

function TWm.Resizable: TTkValue;
begin
  Result := WmCall(['resizable']);
end;

function TWm.SizeFrom(const Who: string): string;
begin
  if Who = '' then
    Result := WmCall(['sizefrom']).AsStr
  else
    Result := WmCall(['sizefrom', Who]).AsStr;
end;

function TWm.State: string;
begin
  Result := WmCall(['state']).AsStr;
end;

procedure TWm.State(const NewState: string);
begin
  WmCall(['state', NewState]);
end;

function TWm.Title: string;
begin
  Result := WmCall(['title']).AsStr;
end;

procedure TWm.Title(const S: string);
begin
  WmCall(['title', S]);
end;

procedure TWm.Transient(AMaster: TMisc);
begin
  WmCall(['transient', AMaster]);
end;

function TWm.Transient: string;
begin
  Result := WmCall(['transient']).AsStr;
end;

procedure TWm.Withdraw;
begin
  WmCall(['withdraw']);
end;

{ ---- Tk ---- }

{ _print_command }
procedure PrintCommand(const Args: array of TTkValue);
begin
  WriteLn(StdErr, TkJoin(Args[0]));
  Flush(StdErr);
end;

constructor TTk.Create;
begin
  Create('', '');
end;

constructor TTk.Create(const ScreenName, BaseName, AClassName: string;
  UseTk, Sync: Boolean; const Use: string);
var
  Base: string;
begin
  CreateBare;
  FW := '.';
  Base := BaseName;
  { the name of the program }
  if Base = '' then
    Base := ExtractFileName(ParamStr(0));
  FTk := TTkApp.Create(ScreenName, Base, AClassName, False, True, UseTk,
    Sync, Use);
  if TkDebug then
    FTk.SetTrace(@PrintCommand);
  if UseTk then
    FinishLoad;
  { the scripts of the user for this program }
  ReadProfile(Base, AClassName);
end;

destructor TTk.Destroy;
begin
  if FAlive then
    try
      CloseWindow;
    except
      on ETclError do
        ;
    end;
  FAlive := False;
  { a new default root may be made later }
  if DefaultRoot = Self then
    DefaultRoot := nil;
  if FOwned <> nil then
    FreeOwned;
  { the interpreter must be the last to go }
  FTk.Free;
  FTk := nil;
  inherited Destroy;
end;

procedure TTk.LoadTk;
begin
  { a second time has no effect }
  if not FTkLoaded then
  begin
    FTk.LoadTk;
    FinishLoad;
  end;
end;

{ _loadtk }
procedure TTk.FinishLoad;
begin
  FTkLoaded := True;
  FAlive := True;
  { Tcl calls tkerror for errors in the background }
  FTk.CreateCommand('tkerror', MakeCallback(TTkErrorCall.Create(False)));
  FTk.CreateCommand('exit', MakeCallback(TTkErrorCall.Create(True)));
  AddString(FTclCommands, 'tkerror');
  AddString(FTclCommands, 'exit');
  { the first window becomes the default root }
  if SupportDefaultRoot and (DefaultRoot = nil) then
    DefaultRoot := Self;
  { closing the window destroys the root }
  Protocol('WM_DELETE_WINDOW', @DestroyWidget);
end;

procedure TTk.CloseWindow;
begin
  if not FAlive then
    Exit;
  CloseChildren;
  FTk.Call(['destroy', FW]);
  ForgetCommands;
  FAlive := False;
  if DefaultRoot = Self then
    DefaultRoot := nil;
end;

procedure TTk.DestroyWidget;
begin
  { the children first, then this window }
  inherited DestroyWidget;
end;

procedure TTk.ReadProfile(const BaseName, AClassName: string);
var
  Home, Text: string;
  N: Integer;
begin
  { as in Python, the file is looked for in the home directory }
  Home := GetEnvironmentVariable('HOME');
  if Home = '' then
    Home := '.';
  { first for the class, then for the program }
  for N := 0 to 1 do
  begin
    if N = 0 then
      Text := AClassName
    else
      Text := BaseName;
    Text := Home + '/.' + Text;
    if FileExists(Text + '.tcl') then
      FTk.Call(['source', Text + '.tcl']);
    if FileExists(Text + '.py') and Assigned(TkProfileHook) then
      TkProfileHook(Self, Text + '.py');
  end;
end;

procedure TTk.ReportCallbackException(E: Exception);
var
  Text: string;
begin
  { the program can take the report over }
  if Assigned(FOnCallbackException) then
  begin
    FOnCallbackException(Self, E);
    Exit;
  end;
  { the name that Python has for this error }
  if E is EPyError then
    Text := EPyError(E).PyName
  else
    Text := E.ClassName;
  WriteLn(StdErr, 'Exception in Tkinter callback');
  if E.Message = '' then
    WriteLn(StdErr, Text)
  else
    WriteLn(StdErr, Text, ': ', E.Message);
  Flush(StdErr);
end;

{ ---- Widget: pack, place, grid ---- }

constructor TWidget.Create(AMaster: TMisc; const AWidgetName: string;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, AWidgetName, Pairs);
end;

procedure TWidget.Pack;
begin
  PackConfigure([]);
end;

procedure TWidget.Pack(const Pairs: array of TTkValue);
begin
  PackConfigure(Pairs);
end;

procedure TWidget.PackConfigure(const Pairs: array of TTkValue);
begin
  FTk.CallArray(TkConcat(['pack', 'configure', LayoutName], Options(Pairs)));
end;

procedure TWidget.PackForget;
begin
  FTk.Call(['pack', 'forget', LayoutName]);
end;

function TWidget.PackInfo: TTkValue;
begin
  Result := InfoDict('pack');
end;

procedure TWidget.Place(const Pairs: array of TTkValue);
begin
  PlaceConfigure(Pairs);
end;

procedure TWidget.PlaceConfigure(const Pairs: array of TTkValue);
begin
  FTk.CallArray(TkConcat(['place', 'configure', LayoutName], Options(Pairs)));
end;

procedure TWidget.PlaceForget;
begin
  FTk.Call(['place', 'forget', LayoutName]);
end;

function TWidget.PlaceInfo: TTkValue;
begin
  Result := InfoDict('place');
end;

procedure TWidget.Grid;
begin
  GridConfigure([]);
end;

procedure TWidget.Grid(const Pairs: array of TTkValue);
begin
  GridConfigure(Pairs);
end;

procedure TWidget.GridConfigure(const Pairs: array of TTkValue);
begin
  FTk.CallArray(TkConcat(['grid', 'configure', LayoutName], Options(Pairs)));
end;

procedure TWidget.GridForget;
begin
  FTk.Call(['grid', 'forget', LayoutName]);
end;

procedure TWidget.GridRemove;
begin
  FTk.Call(['grid', 'remove', LayoutName]);
end;

function TWidget.GridInfo: TTkValue;
begin
  Result := InfoDict('grid');
end;

{ ---- XView, YView ---- }

function TXViewWidget.XView: TDoubleArray;
begin
  Result := GetDoubles(WCall(['xview']));
end;

procedure TXViewWidget.XViewArgs(const Args: array of TTkValue);
begin
  WCallCat(['xview'], TkArray(Args));
end;

procedure TXViewWidget.XViewMoveTo(Fraction: Double);
begin
  WCall(['xview', 'moveto', Fraction]);
end;

procedure TXViewWidget.XViewScroll(Number: Integer; const What: string);
begin
  WCall(['xview', 'scroll', Number, What]);
end;

function TXYViewWidget.YView: TDoubleArray;
begin
  Result := GetDoubles(WCall(['yview']));
end;

procedure TXYViewWidget.YViewArgs(const Args: array of TTkValue);
begin
  WCallCat(['yview'], TkArray(Args));
end;

procedure TXYViewWidget.YViewMoveTo(Fraction: Double);
begin
  WCall(['yview', 'moveto', Fraction]);
end;

procedure TXYViewWidget.YViewScroll(Number: Integer; const What: string);
begin
  WCall(['yview', 'scroll', Number, What]);
end;

{ ---- Toplevel ---- }

constructor TToplevel.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TToplevel.Create(AMaster: TMisc; const Pairs: array of TTkValue);
const
  WM_KEYS: array[0..4] of string = ('screen', 'class_', 'class', 'visual',
    'colormap');
var
  Cnf: TTkValue;
  Extra: TTkValueArray;
  Key, Opt: string;
begin
  CreateBare;
  Cnf := TkCnfMerge(Pairs);
  Extra := nil;
  { these options only work when the window is made }
  for Key in WM_KEYS do
    if Cnf.HasKey(Key) then
    begin
      Opt := '-' + Key;
      if Opt[Length(Opt)] = '_' then
        { without the underscore }
        SetLength(Opt, Length(Opt) - 1);
      Extra := TkConcat(Extra, [Opt, Cnf[Key]]);
      Cnf.Remove(Key);
    end;
  BuildExtra(AMaster, 'toplevel', Cnf, Extra);
  { a new window takes the texts of the root }
  IconName(Root.IconName);
  Title(Root.Title);
  Protocol('WM_DELETE_WINDOW', @DestroyWidget);
end;

{ ---- Button ---- }

constructor TButton.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TButton.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'button', Pairs);
end;

procedure TButton.Flash;
begin
  WCall(['flash']);
end;

function TButton.Invoke: TTkValue;
begin
  Result := WCall(['invoke']);
end;

{ ---- Canvas ---- }

constructor TCanvas.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TCanvas.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'canvas', Pairs);
end;

procedure TCanvas.AddTag(const Args: array of TTkValue);
begin
  WCallCat(['addtag'], TkArray(Args));
end;

procedure TCanvas.AddTagBy(const Args: array of TTkValue);
begin
  AddTag(Args);
end;

procedure TCanvas.AddTagAbove(const NewTag: string;
  const TagOrId: TTkValue);
begin
  AddTagBy([NewTag, 'above', TagOrId]);
end;

procedure TCanvas.AddTagAll(const NewTag: string);
begin
  AddTagBy([NewTag, 'all']);
end;

procedure TCanvas.AddTagBelow(const NewTag: string;
  const TagOrId: TTkValue);
begin
  AddTagBy([NewTag, 'below', TagOrId]);
end;

procedure TCanvas.AddTagClosest(const NewTag: string; const X, Y: TTkValue);
begin
  AddTagBy([NewTag, 'closest', X, Y]);
end;

procedure TCanvas.AddTagClosest(const NewTag: string;
  const X, Y, Halo, Start: TTkValue);
begin
  AddTagBy([NewTag, 'closest', X, Y, Halo, Start]);
end;

procedure TCanvas.AddTagEnclosed(const NewTag: string;
  const X1, Y1, X2, Y2: TTkValue);
begin
  AddTagBy([NewTag, 'enclosed', X1, Y1, X2, Y2]);
end;

procedure TCanvas.AddTagOverlapping(const NewTag: string;
  const X1, Y1, X2, Y2: TTkValue);
begin
  AddTagBy([NewTag, 'overlapping', X1, Y1, X2, Y2]);
end;

procedure TCanvas.AddTagWithTag(const NewTag: string;
  const TagOrId: TTkValue);
begin
  AddTagBy([NewTag, 'withtag', TagOrId]);
end;

function TCanvas.BBox(const Args: array of TTkValue): TIntArray;
begin
  Result := GetInts(WCallCat(['bbox'], TkArray(Args)));
end;

procedure TCanvas.TagUnbind(const TagOrId: TTkValue;
  const Sequence, FuncId: string);
begin
  { the bindings of an item, not of the widget }
  DoUnbind([FW, 'bind', TagOrId, Sequence], FuncId);
end;

function TCanvas.TagBind(const TagOrId: TTkValue; const Sequence: string;
  const Func: TTkValue; Add: Boolean): string;
begin
  Result := DoBind([FW, 'bind', TagOrId], Sequence, Func, Add).AsStr;
end;

function TCanvas.CanvasX(const ScreenX: TTkValue): Double;
begin
  Result := FTk.GetDouble(WCall(['canvasx', ScreenX]));
end;

function TCanvas.CanvasX(const ScreenX, GridSpacing: TTkValue): Double;
begin
  Result := FTk.GetDouble(WCall(['canvasx', ScreenX, GridSpacing]));
end;

function TCanvas.CanvasY(const ScreenY: TTkValue): Double;
begin
  Result := FTk.GetDouble(WCall(['canvasy', ScreenY]));
end;

function TCanvas.CanvasY(const ScreenY, GridSpacing: TTkValue): Double;
begin
  Result := FTk.GetDouble(WCall(['canvasy', ScreenY, GridSpacing]));
end;

function TCanvas.Coords(const Args: array of TTkValue): TDoubleArray;
begin
  Result := GetDoubles(WCallCat(['coords'],
    { coordinates may come one by one or as lists }
    TkFlatten(TkTuple(Args)).Items));
end;

function TCanvas.CreateItem(const ItemKind: string; const Args,
  Pairs: array of TTkValue): Integer;
begin
  { Tk gives the number of the new item }
  Result := FTk.GetInt(WCallCat(['create', ItemKind],
    TkConcat(TkFlatten(TkTuple(Args)).Items, Options(Pairs))));
end;

function TCanvas.CreateArc(const Args: array of TTkValue): Integer;
begin
  Result := CreateItem('arc', Args, []);
end;

function TCanvas.CreateArc(const Args, Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('arc', Args, Pairs);
end;

function TCanvas.CreateBitmap(const Args,
  Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('bitmap', Args, Pairs);
end;

function TCanvas.CreateImage(const Args, Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('image', Args, Pairs);
end;

function TCanvas.CreateLine(const Args: array of TTkValue): Integer;
begin
  Result := CreateItem('line', Args, []);
end;

function TCanvas.CreateLine(const Args, Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('line', Args, Pairs);
end;

function TCanvas.CreateOval(const Args: array of TTkValue): Integer;
begin
  Result := CreateItem('oval', Args, []);
end;

function TCanvas.CreateOval(const Args, Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('oval', Args, Pairs);
end;

function TCanvas.CreatePolygon(const Args: array of TTkValue): Integer;
begin
  Result := CreateItem('polygon', Args, []);
end;

function TCanvas.CreatePolygon(const Args,
  Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('polygon', Args, Pairs);
end;

function TCanvas.CreateRectangle(const Args: array of TTkValue): Integer;
begin
  Result := CreateItem('rectangle', Args, []);
end;

function TCanvas.CreateRectangle(const Args,
  Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('rectangle', Args, Pairs);
end;

function TCanvas.CreateText(const Args, Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('text', Args, Pairs);
end;

function TCanvas.CreateWindow(const Args,
  Pairs: array of TTkValue): Integer;
begin
  Result := CreateItem('window', Args, Pairs);
end;

procedure TCanvas.DChars(const Args: array of TTkValue);
begin
  WCallCat(['dchars'], TkArray(Args));
end;

procedure TCanvas.Delete(const Args: array of TTkValue);
begin
  WCallCat(['delete'], TkArray(Args));
end;

procedure TCanvas.DTag(const Args: array of TTkValue);
begin
  WCallCat(['dtag'], TkArray(Args));
end;

function TCanvas.FindBy(const Args: array of TTkValue): TIntArray;
begin
  Result := GetInts(WCallCat(['find'], TkArray(Args)));
end;

function TCanvas.Find(const Args: array of TTkValue): TIntArray;
begin
  Result := FindBy(Args);
end;

function TCanvas.FindAbove(const TagOrId: TTkValue): TIntArray;
begin
  Result := FindBy(['above', TagOrId]);
end;

function TCanvas.FindAll: TIntArray;
begin
  Result := FindBy(['all']);
end;

function TCanvas.FindBelow(const TagOrId: TTkValue): TIntArray;
begin
  Result := FindBy(['below', TagOrId]);
end;

function TCanvas.FindClosest(const X, Y: TTkValue): TIntArray;
begin
  Result := FindBy(['closest', X, Y]);
end;

function TCanvas.FindClosest(const X, Y, Halo, Start: TTkValue): TIntArray;
begin
  Result := FindBy(['closest', X, Y, Halo, Start]);
end;

function TCanvas.FindEnclosed(const X1, Y1, X2, Y2: TTkValue): TIntArray;
begin
  Result := FindBy(['enclosed', X1, Y1, X2, Y2]);
end;

function TCanvas.FindOverlapping(const X1, Y1, X2, Y2: TTkValue): TIntArray;
begin
  Result := FindBy(['overlapping', X1, Y1, X2, Y2]);
end;

function TCanvas.FindWithTag(const TagOrId: TTkValue): TIntArray;
begin
  Result := FindBy(['withtag', TagOrId]);
end;

function TCanvas.ItemFocus: TTkValue;
begin
  Result := WCall(['focus']);
end;

procedure TCanvas.ItemFocus(const TagOrId: TTkValue);
begin
  WCall(['focus', TagOrId]);
end;

function TCanvas.GetTags(const TagOrId: TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['gettags', TagOrId]));
end;

procedure TCanvas.ICursor(const TagOrId, Idx: TTkValue);
begin
  WCall(['icursor', TagOrId, Idx]);
end;

function TCanvas.Index(const TagOrId, Idx: TTkValue): Integer;
begin
  Result := FTk.GetInt(WCall(['index', TagOrId, Idx]));
end;

procedure TCanvas.Insert(const TagOrId, Before: TTkValue; const S: string);
begin
  WCall(['insert', TagOrId, Before, S]);
end;

function TCanvas.ItemCGet(const TagOrId: TTkValue;
  const Option: string): TTkValue;
begin
  { one option of an item }
  Result := WCall(['itemcget', TagOrId, '-' + Option]);
end;

function TCanvas.ItemConfigure(const TagOrId: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := DoConfigure(['itemconfigure', TagOrId], Pairs);
end;

procedure TCanvas.ItemConfig(const TagOrId: TTkValue;
  const Pairs: array of TTkValue);
begin
  DoConfigure(['itemconfigure', TagOrId], Pairs);
end;

procedure TCanvas.TagLower(const TagOrId: TTkValue);
begin
  WCall(['lower', TagOrId]);
end;

procedure TCanvas.TagLower(const TagOrId, BelowThis: TTkValue);
begin
  WCall(['lower', TagOrId, BelowThis]);
end;

procedure TCanvas.TagRaise(const TagOrId: TTkValue);
begin
  WCall(['raise', TagOrId]);
end;

procedure TCanvas.TagRaise(const TagOrId, AboveThis: TTkValue);
begin
  WCall(['raise', TagOrId, AboveThis]);
end;

procedure TCanvas.Move(const TagOrId, DX, DY: TTkValue);
begin
  WCall(['move', TagOrId, DX, DY]);
end;

procedure TCanvas.MoveTo(const TagOrId, X, Y: TTkValue);
begin
  WCall(['moveto', TagOrId, X, Y]);
end;

function TCanvas.PostScript(const Pairs: array of TTkValue): string;
begin
  Result := WCallCat(['postscript'], Options(Pairs)).AsStr;
end;

procedure TCanvas.Scale(const TagOrId, XOrigin, YOrigin, XScale,
  YScale: TTkValue);
begin
  WCall(['scale', TagOrId, XOrigin, YOrigin, XScale, YScale]);
end;

procedure TCanvas.ScanMark(X, Y: Integer);
begin
  WCall(['scan', 'mark', X, Y]);
end;

procedure TCanvas.ScanDragTo(X, Y: Integer; Gain: Integer);
begin
  WCall(['scan', 'dragto', X, Y, Gain]);
end;

procedure TCanvas.SelectAdjust(const TagOrId, Idx: TTkValue);
begin
  WCall(['select', 'adjust', TagOrId, Idx]);
end;

procedure TCanvas.SelectClear;
begin
  WCall(['select', 'clear']);
end;

procedure TCanvas.SelectFrom(const TagOrId, Idx: TTkValue);
begin
  WCall(['select', 'from', TagOrId, Idx]);
end;

function TCanvas.SelectItem: TTkValue;
begin
  Result := WCall(['select', 'item']);
  { an empty text if no item has the selection }
  if not Result.AsBool then
    Result := TkNone;
end;

procedure TCanvas.SelectTo(const TagOrId, Idx: TTkValue);
begin
  WCall(['select', 'to', TagOrId, Idx]);
end;

function TCanvas.ItemType(const TagOrId: TTkValue): string;
begin
  Result := WCall(['type', TagOrId]).AsStr;
end;

{ ---- Checkbutton ---- }

constructor TCheckbutton.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TCheckbutton.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'checkbutton', Pairs);
end;

{ The names of the buttons differ in the whole program, for the default
  variable of a button is called like the button. }
procedure TCheckbutton.Setup(AMaster: TMisc; var Cnf: TTkValue);
var
  Text: string;
begin
  if not Cnf.HasKey('name') or not Cnf['name'].AsBool then
  begin
    Text := LowerCase(ClassName);
    if Text[1] = 't' then
      System.Delete(Text, 1, 1);
    { one counter for all windows }
    Inc(CheckbuttonCount);
    Cnf.Put('name', '!' + Text + '-' + IntToStr(CheckbuttonCount));
  end;
  inherited Setup(AMaster, Cnf);
end;

procedure TCheckbutton.Deselect;
begin
  WCall(['deselect']);
end;

procedure TCheckbutton.Flash;
begin
  WCall(['flash']);
end;

function TCheckbutton.Invoke: TTkValue;
begin
  Result := WCall(['invoke']);
end;

procedure TCheckbutton.Select;
begin
  WCall(['select']);
end;

procedure TCheckbutton.Toggle;
begin
  WCall(['toggle']);
end;

{ ---- Entry ---- }

constructor TEntry.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TEntry.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'entry', Pairs);
end;

procedure TEntry.Delete(const First: TTkValue);
begin
  WCall(['delete', First]);
end;

procedure TEntry.Delete(const First, Last: TTkValue);
begin
  WCall(['delete', First, Last]);
end;

function TEntry.Get: string;
begin
  Result := WCall(['get']).AsStr;
end;

procedure TEntry.ICursor(const Idx: TTkValue);
begin
  WCall(['icursor', Idx]);
end;

function TEntry.Index(const Idx: TTkValue): Integer;
begin
  Result := FTk.GetInt(WCall(['index', Idx]));
end;

procedure TEntry.Insert(const Idx: TTkValue; const S: string);
begin
  WCall(['insert', Idx, S]);
end;

procedure TEntry.ScanMark(X: Integer);
begin
  WCall(['scan', 'mark', X]);
end;

procedure TEntry.ScanDragTo(X: Integer);
begin
  WCall(['scan', 'dragto', X]);
end;

procedure TEntry.SelectionAdjust(const Idx: TTkValue);
begin
  WCall(['selection', 'adjust', Idx]);
end;

procedure TEntry.SelectAdjust(const Idx: TTkValue);
begin
  SelectionAdjust(Idx);
end;

procedure TEntry.SelectionClear;
begin
  WCall(['selection', 'clear']);
end;

procedure TEntry.SelectClear;
begin
  SelectionClear;
end;

procedure TEntry.SelectionFrom(const Idx: TTkValue);
begin
  WCall(['selection', 'from', Idx]);
end;

procedure TEntry.SelectFrom(const Idx: TTkValue);
begin
  SelectionFrom(Idx);
end;

function TEntry.SelectionPresent: Boolean;
begin
  Result := FTk.GetBoolean(WCall(['selection', 'present']));
end;

function TEntry.SelectPresent: Boolean;
begin
  Result := SelectionPresent;
end;

procedure TEntry.SelectionRange(const First, Last: TTkValue);
begin
  WCall(['selection', 'range', First, Last]);
end;

procedure TEntry.SelectRange(const First, Last: TTkValue);
begin
  SelectionRange(First, Last);
end;

procedure TEntry.SelectionTo(const Idx: TTkValue);
begin
  WCall(['selection', 'to', Idx]);
end;

procedure TEntry.SelectTo(const Idx: TTkValue);
begin
  SelectionTo(Idx);
end;

{ ---- Frame, Label ---- }

constructor TFrame.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TFrame.Create(AMaster: TMisc; const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
  Extra: TTkValueArray;
begin
  CreateBare;
  Cnf := TkCnfMerge(Pairs);
  Extra := nil;
  { the class must be known when the frame is made }
  if Cnf.HasKey('class_') then
  begin
    Extra := TkArray(['-class', Cnf['class_']]);
    Cnf.Remove('class_');
  end
  else if Cnf.HasKey('class') then
  begin
    Extra := TkArray(['-class', Cnf['class']]);
    Cnf.Remove('class');
  end;
  BuildExtra(AMaster, 'frame', Cnf, Extra);
end;

constructor TLabel.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TLabel.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'label', Pairs);
end;

{ ---- Listbox ---- }

constructor TListbox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TListbox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'listbox', Pairs);
end;

procedure TListbox.Activate(const Idx: TTkValue);
begin
  WCall(['activate', Idx]);
end;

function TListbox.BBox(const Idx: TTkValue): TIntArray;
begin
  Result := GetInts(WCall(['bbox', Idx]));
end;

function TListbox.CurSelection: TIntArray;
begin
  Result := GetInts(WCall(['curselection']));
end;

procedure TListbox.Delete(const First: TTkValue);
begin
  WCall(['delete', First]);
end;

procedure TListbox.Delete(const First, Last: TTkValue);
begin
  WCall(['delete', First, Last]);
end;

function TListbox.Get(const Idx: TTkValue): string;
begin
  Result := WCall(['get', Idx]).AsStr;
end;

function TListbox.Get(const First, Last: TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['get', First, Last]));
end;

function TListbox.Index(const Idx: TTkValue): Integer;
var
  V: TTkValue;
begin
  V := WCall(['index', Idx]);
  { the list is empty }
  if V.AsStr = 'none' then
    Result := -1
  else
    Result := FTk.GetInt(V);
end;

procedure TListbox.Insert(const Idx: TTkValue;
  const Elements: array of TTkValue);
begin
  WCallCat(['insert', Idx], TkArray(Elements));
end;

function TListbox.Nearest(Y: Integer): Integer;
begin
  Result := FTk.GetInt(WCall(['nearest', Y]));
end;

procedure TListbox.ScanMark(X, Y: Integer);
begin
  WCall(['scan', 'mark', X, Y]);
end;

procedure TListbox.ScanDragTo(X, Y: Integer);
begin
  WCall(['scan', 'dragto', X, Y]);
end;

procedure TListbox.See(const Idx: TTkValue);
begin
  WCall(['see', Idx]);
end;

procedure TListbox.SelectionAnchor(const Idx: TTkValue);
begin
  WCall(['selection', 'anchor', Idx]);
end;

procedure TListbox.SelectionClear(const First: TTkValue);
begin
  WCall(['selection', 'clear', First]);
end;

procedure TListbox.SelectionClear(const First, Last: TTkValue);
begin
  WCall(['selection', 'clear', First, Last]);
end;

function TListbox.SelectionIncludes(const Idx: TTkValue): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['selection', 'includes', Idx]));
end;

procedure TListbox.SelectionSet(const First: TTkValue);
begin
  WCall(['selection', 'set', First]);
end;

procedure TListbox.SelectionSet(const First, Last: TTkValue);
begin
  WCall(['selection', 'set', First, Last]);
end;

function TListbox.Size: Integer;
begin
  Result := FTk.GetInt(WCall(['size']));
end;

function TListbox.ItemCGet(const Idx: TTkValue;
  const Option: string): TTkValue;
begin
  Result := WCall(['itemcget', Idx, '-' + Option]);
end;

function TListbox.ItemConfigure(const Idx: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := DoConfigure(['itemconfigure', Idx], Pairs);
end;

{ ---- Menu ---- }

constructor TMenu.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TMenu.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'menu', Pairs);
end;

procedure TMenu.TkPopup(X, Y: Integer);
begin
  TkPopup(X, Y, '');
end;

procedure TMenu.TkPopup(X, Y: Integer; const Entry: TTkValue);
begin
  FTk.Call(['tk_popup', FW, X, Y, Entry]);
end;

procedure TMenu.Activate(const Idx: TTkValue);
begin
  WCall(['activate', Idx]);
end;

procedure TMenu.Add(const ItemKind: string; const Pairs: array of TTkValue);
begin
  WCallCat(['add', ItemKind], Options(Pairs));
end;

procedure TMenu.AddCascade(const Pairs: array of TTkValue);
begin
  Add('cascade', Pairs);
end;

procedure TMenu.AddCheckbutton(const Pairs: array of TTkValue);
begin
  Add('checkbutton', Pairs);
end;

procedure TMenu.AddCommand(const Pairs: array of TTkValue);
begin
  Add('command', Pairs);
end;

procedure TMenu.AddRadiobutton(const Pairs: array of TTkValue);
begin
  Add('radiobutton', Pairs);
end;

procedure TMenu.AddSeparator;
begin
  Add('separator', []);
end;

procedure TMenu.AddSeparator(const Pairs: array of TTkValue);
begin
  Add('separator', Pairs);
end;

procedure TMenu.Insert(const Idx: TTkValue; const ItemKind: string;
  const Pairs: array of TTkValue);
begin
  WCallCat(['insert', Idx, ItemKind], Options(Pairs));
end;

procedure TMenu.InsertCascade(const Idx: TTkValue;
  const Pairs: array of TTkValue);
begin
  Insert(Idx, 'cascade', Pairs);
end;

procedure TMenu.InsertCheckbutton(const Idx: TTkValue;
  const Pairs: array of TTkValue);
begin
  Insert(Idx, 'checkbutton', Pairs);
end;

procedure TMenu.InsertCommand(const Idx: TTkValue;
  const Pairs: array of TTkValue);
begin
  Insert(Idx, 'command', Pairs);
end;

procedure TMenu.InsertRadiobutton(const Idx: TTkValue;
  const Pairs: array of TTkValue);
begin
  Insert(Idx, 'radiobutton', Pairs);
end;

procedure TMenu.InsertSeparator(const Idx: TTkValue);
begin
  Insert(Idx, 'separator', []);
end;

procedure TMenu.Delete(const Idx: TTkValue);
begin
  Delete(Idx, Idx);
end;

procedure TMenu.Delete(const Index1, Index2: TTkValue);
var
  First, Last, N: Integer;
  Command: string;
begin
  First := Index(Index1);
  Last := Index(Index2);
  { the menu has no entries there }
  if (First < 0) or (Last < 0) then
  begin
    First := 0;
    Last := -1;
  end;
  { the functions of the entries are not needed any more }
  for N := First to Last do
    { only some kinds of entries have a command }
    if EntryConfigure(N, []).HasKey('command') then
    begin
      Command := EntryCGet(N, 'command').AsStr;
      if Command <> '' then
        DeleteCommand(Command);
    end;
  WCall(['delete', Index1, Index2]);
end;

function TMenu.EntryCGet(const Idx: TTkValue;
  const Option: string): TTkValue;
begin
  Result := WCall(['entrycget', Idx, '-' + Option]);
end;

function TMenu.EntryConfigure(const Idx: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := DoConfigure(['entryconfigure', Idx], Pairs);
end;

procedure TMenu.EntryConfig(const Idx: TTkValue;
  const Pairs: array of TTkValue);
begin
  DoConfigure(['entryconfigure', Idx], Pairs);
end;

function TMenu.Index(const Idx: TTkValue): Integer;
var
  V: TTkValue;
begin
  V := WCall(['index', Idx]);
  { no such entry }
  if (V.AsStr = 'none') or (V.AsStr = '') then
    Result := -1
  else
    Result := FTk.GetInt(V);
end;

function TMenu.Invoke(const Idx: TTkValue): TTkValue;
begin
  Result := WCall(['invoke', Idx]);
end;

procedure TMenu.Post(X, Y: Integer);
begin
  WCall(['post', X, Y]);
end;

function TMenu.ItemType(const Idx: TTkValue): string;
begin
  Result := WCall(['type', Idx]).AsStr;
end;

procedure TMenu.Unpost;
begin
  WCall(['unpost']);
end;

function TMenu.XPosition(const Idx: TTkValue): Integer;
begin
  Result := FTk.GetInt(WCall(['xposition', Idx]));
end;

function TMenu.YPosition(const Idx: TTkValue): Integer;
begin
  Result := FTk.GetInt(WCall(['yposition', Idx]));
end;

constructor TMenubutton.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TMenubutton.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'menubutton', Pairs);
end;

constructor TMessage.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TMessage.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'message', Pairs);
end;

{ ---- Radiobutton ---- }

constructor TRadiobutton.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TRadiobutton.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'radiobutton', Pairs);
end;

procedure TRadiobutton.Deselect;
begin
  WCall(['deselect']);
end;

procedure TRadiobutton.Flash;
begin
  WCall(['flash']);
end;

function TRadiobutton.Invoke: TTkValue;
begin
  Result := WCall(['invoke']);
end;

procedure TRadiobutton.Select;
begin
  WCall(['select']);
end;

{ ---- Scale, Scrollbar ---- }

constructor TScale.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScale.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'scale', Pairs);
end;

function TScale.Get: TTkValue;
var
  V: TTkValue;
begin
  V := WCall(['get']);
  { the number has its type already }
  if V.Kind = tvFloat then
    Exit(V);
  { an integer if possible, or else a float }
  try
    Result := FTk.GetInt(V);
  except
    on ETclError do
      Result := FTk.GetDouble(V);
  end;
end;

procedure TScale.SetValue(const Value: TTkValue);
begin
  WCall(['set', Value]);
end;

function TScale.Coords: TIntArray;
begin
  Result := GetInts(WCall(['coords']));
end;

function TScale.Coords(const Value: TTkValue): TIntArray;
begin
  Result := GetInts(WCall(['coords', Value]));
end;

function TScale.Identify(X, Y: Integer): string;
begin
  Result := WCall(['identify', X, Y]).AsStr;
end;

constructor TScrollbar.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrollbar.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'scrollbar', Pairs);
end;

function TScrollbar.Activate: string;
begin
  Result := WCall(['activate']).AsStr;
end;

procedure TScrollbar.Activate(const Element: string);
begin
  WCall(['activate', Element]);
end;

function TScrollbar.Delta(DeltaX, DeltaY: Integer): Double;
begin
  Result := FTk.GetDouble(WCall(['delta', DeltaX, DeltaY]));
end;

function TScrollbar.Fraction(X, Y: Integer): Double;
begin
  Result := FTk.GetDouble(WCall(['fraction', X, Y]));
end;

function TScrollbar.Identify(X, Y: Integer): string;
begin
  Result := WCall(['identify', X, Y]).AsStr;
end;

function TScrollbar.Get: TDoubleArray;
begin
  Result := GetDoubles(WCall(['get']));
end;

procedure TScrollbar.SetValue(const First, Last: TTkValue);
begin
  WCall(['set', First, Last]);
end;

procedure TScrollbar.SetArgs(const Args: array of TTkValue);
begin
  { the two numbers that a widget gives to its scroll bar }
  WCallCat(['set'], TkArray(Args));
end;

{ ---- Text ---- }

constructor TText.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TText.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'text', Pairs);
end;

function TText.BBox(const Idx: TTkValue): TIntArray;
begin
  Result := GetInts(WCall(['bbox', Idx]));
end;

function TText.Compare(const Index1: TTkValue; const Op: string;
  const Index2: TTkValue): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['compare', Index1, Op, Index2]));
end;

function DashNames(const Kinds: array of string): TTkValueArray;
var
  N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Kinds));
  for N := 0 to High(Kinds) do
    { the options begin with a minus sign }
    Result[N] := '-' + Kinds[N];
end;

function TText.Count(const Index1, Index2: TTkValue;
  const Kinds: array of string): TTkValue;
begin
  Result := WCall(TkConcat(TkConcat(['count'], DashNames(Kinds)),
    [Index1, Index2]));
  { 0 is given as None, as in Python 3.12 }
  if not Result.AsBool then
    Result := TkNone
  { one number is still a list }
  else if Length(Kinds) <= 1 then
    Result := TkTuple([Result]);
end;

function TText.Debug: Boolean;
begin
  Result := FTk.GetBoolean(WCall(['debug']));
end;

procedure TText.Debug(Flag: Boolean);
begin
  WCall(['debug', Flag]);
end;

procedure TText.Delete(const Index1: TTkValue);
begin
  WCall(['delete', Index1]);
end;

procedure TText.Delete(const Index1, Index2: TTkValue);
begin
  WCall(['delete', Index1, Index2]);
end;

function TText.DLineInfo(const Idx: TTkValue): TIntArray;
begin
  Result := GetInts(WCall(['dlineinfo', Idx]));
end;

procedure TText.DumpTriple(const Args: array of TTkValue);
begin
  { Tk calls this for each piece of the text }
  SetLength(FDump, Length(FDump) + 1);
  FDump[High(FDump)].Key := Args[0].AsStr;
  FDump[High(FDump)].Value := Args[1].AsStr;
  FDump[High(FDump)].Index := Args[2].AsStr;
end;

function TText.Dump(const Index1, Index2: TTkValue;
  const Kinds: array of string): TTextDumpArray;
begin
  { the pieces of an earlier call }
  FDump := nil;
  DumpTo(Index1, Index2, @DumpTriple, Kinds);
  Result := FDump;
  FDump := nil;
end;

procedure TText.DumpTo(const Index1, Index2, Command: TTkValue;
  const Kinds: array of string);
var
  Text: string;
begin
  if Command.Kind = tvCallback then
    Text := RegisterFunc(Command)
  else
    Text := Command.AsStr;
  try
    { the command gets the key, the value and the place }
    WCall(TkConcat(TkConcat(['dump', '-command', Text], DashNames(Kinds)),
      [Index1, Index2]));
  finally
    { not needed any more }
    if Command.Kind = tvCallback then
      DeleteCommand(Text);
  end;
end;

function TText.Edit(const Args: array of TTkValue): TTkValue;
begin
  Result := WCallCat(['edit'], TkArray(Args));
end;

function TText.EditModified: Boolean;
begin
  Result := FTk.GetBoolean(Edit(['modified']));
end;

procedure TText.EditModified(Flag: Boolean);
begin
  Edit(['modified', Flag]);
end;

procedure TText.EditRedo;
begin
  Edit(['redo']);
end;

procedure TText.EditReset;
begin
  Edit(['reset']);
end;

procedure TText.EditSeparator;
begin
  Edit(['separator']);
end;

procedure TText.EditUndo;
begin
  Edit(['undo']);
end;

function TText.Get(const Index1: TTkValue): string;
begin
  Result := WCall(['get', Index1]).AsStr;
end;

function TText.Get(const Index1, Index2: TTkValue): string;
begin
  Result := WCall(['get', Index1, Index2]).AsStr;
end;

{ with a minus in front and no underscore behind }
function TText.OptionName(const Option: string): string;
begin
  Result := Option;
  if Copy(Result, 1, 1) <> '-' then
    Result := '-' + Result;
  if Result[Length(Result)] = '_' then
    SetLength(Result, Length(Result) - 1);
end;

function TText.ImageCGet(const Idx: TTkValue;
  const Option: string): TTkValue;
begin
  Result := WCall(['image', 'cget', Idx, OptionName(Option)]);
end;

function TText.ImageConfigure(const Idx: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := DoConfigure(['image', 'configure', Idx], Pairs);
end;

function TText.ImageCreate(const Idx: TTkValue;
  const Pairs: array of TTkValue): string;
begin
  Result := WCallCat(['image', 'create', Idx], Options(Pairs)).AsStr;
end;

function TText.EmbeddedImageNames: TTkValue;
begin
  Result := WCall(['image', 'names']);
end;

function TText.Index(const Idx: TTkValue): string;
begin
  Result := WCall(['index', Idx]).AsStr;
end;

procedure TText.Insert(const Idx: TTkValue; const Chars: string);
begin
  WCall(['insert', Idx, Chars]);
end;

procedure TText.Insert(const Idx: TTkValue; const Chars: string;
  const Tags: array of TTkValue);
begin
  WCallCat(['insert', Idx, Chars], TkArray(Tags));
end;

function TText.MarkGravity(const MarkName: string): string;
begin
  Result := WCall(['mark', 'gravity', MarkName]).AsStr;
end;

procedure TText.MarkGravity(const MarkName, Direction: string);
begin
  WCall(['mark', 'gravity', MarkName, Direction]);
end;

function TText.MarkNames: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['mark', 'names']));
end;

procedure TText.MarkSet(const MarkName: string; const Idx: TTkValue);
begin
  WCall(['mark', 'set', MarkName, Idx]);
end;

procedure TText.MarkUnset(const Names: array of TTkValue);
begin
  WCallCat(['mark', 'unset'], TkArray(Names));
end;

function TText.MarkNext(const Idx: TTkValue): string;
begin
  Result := WCall(['mark', 'next', Idx]).AsStr;
end;

function TText.MarkPrevious(const Idx: TTkValue): string;
begin
  Result := WCall(['mark', 'previous', Idx]).AsStr;
end;

procedure TText.PeerCreate(const NewPathName: string;
  const Pairs: array of TTkValue);
begin
  WCallCat(['peer', 'create', NewPathName], Options(Pairs));
end;

function TText.PeerNames: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['peer', 'names']));
end;

procedure TText.Replace(const Index1, Index2: TTkValue;
  const Chars: string);
begin
  WCall(['replace', Index1, Index2, Chars]);
end;

procedure TText.Replace(const Index1, Index2: TTkValue;
  const Chars: string; const Tags: array of TTkValue);
begin
  WCallCat(['replace', Index1, Index2, Chars], TkArray(Tags));
end;

procedure TText.ScanMark(X, Y: Integer);
begin
  WCall(['scan', 'mark', X, Y]);
end;

procedure TText.ScanDragTo(X, Y: Integer);
begin
  WCall(['scan', 'dragto', X, Y]);
end;

function TText.Search(const Pattern: string;
  const Idx: TTkValue): string;
begin
  Result := Search(Pattern, Idx, TkNone, []);
end;

function TText.Search(const Pattern: string;
  const Idx, StopIndex: TTkValue; const Flags: array of string;
  Count_: TVariable): string;
const
  ORDER: array[0..5] of string = ('forwards', 'backwards', 'exact',
    'regexp', 'nocase', 'elide');
var
  Args: TTkValueArray;
  Text, Flag: string;
begin
  Args := TkArray(['search']);
  { the order of the options as in Python }
  for Text in ORDER do
    for Flag in Flags do
      if Flag = Text then
        Args := TkConcat(Args, ['-' + Text]);
  { Tk puts the number of characters found into this variable }
  if Count_ <> nil then
    Args := TkConcat(Args, ['-count', Count_]);
  { the pattern must not be taken for an option }
  if Copy(Pattern, 1, 1) = '-' then
    Args := TkConcat(Args, ['--']);
  Args := TkConcat(Args, [Pattern, Idx]);
  if StopIndex.AsBool then
    Args := TkConcat(Args, [StopIndex]);
  Result := WCall(Args).AsStr;
end;

procedure TText.See(const Idx: TTkValue);
begin
  WCall(['see', Idx]);
end;

procedure TText.TagAdd(const TagName: string; const Index1: TTkValue);
begin
  WCall(['tag', 'add', TagName, Index1]);
end;

procedure TText.TagAdd(const TagName: string;
  const Index1, Index2: TTkValue);
begin
  WCall(['tag', 'add', TagName, Index1, Index2]);
end;

procedure TText.TagAdd(const TagName: string;
  const Index1, Index2: TTkValue; const More: array of TTkValue);
begin
  WCallCat(['tag', 'add', TagName, Index1, Index2], TkArray(More));
end;

procedure TText.TagUnbind(const TagName, Sequence, FuncId: string);
begin
  DoUnbind([FW, 'tag', 'bind', TagName, Sequence], FuncId);
end;

function TText.TagBind(const TagName, Sequence: string;
  const Func: TTkValue; Add: Boolean): string;
begin
  Result := DoBind([FW, 'tag', 'bind', TagName], Sequence, Func, Add).AsStr;
end;

function TText.TagCGet(const TagName, Option: string): TTkValue;
begin
  Result := WCall(['tag', 'cget', TagName, OptionName(Option)]);
end;

function TText.TagConfigure(const TagName: string;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := DoConfigure(['tag', 'configure', TagName], Pairs);
end;

procedure TText.TagConfig(const TagName: string;
  const Pairs: array of TTkValue);
begin
  DoConfigure(['tag', 'configure', TagName], Pairs);
end;

procedure TText.TagDelete(const Names: array of TTkValue);
begin
  WCallCat(['tag', 'delete'], TkArray(Names));
end;

procedure TText.TagLower(const TagName: string);
begin
  WCall(['tag', 'lower', TagName]);
end;

procedure TText.TagLower(const TagName, BelowThis: string);
begin
  WCall(['tag', 'lower', TagName, BelowThis]);
end;

function TText.TagNames: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tag', 'names']));
end;

function TText.TagNames(const Idx: TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tag', 'names', Idx]));
end;

function TText.TagNextRange(const TagName: string;
  const Index1: TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tag', 'nextrange', TagName, Index1]));
end;

function TText.TagNextRange(const TagName: string;
  const Index1, Index2: TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tag', 'nextrange', TagName, Index1,
    Index2]));
end;

function TText.TagPrevRange(const TagName: string;
  const Index1: TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tag', 'prevrange', TagName, Index1]));
end;

function TText.TagPrevRange(const TagName: string;
  const Index1, Index2: TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tag', 'prevrange', TagName, Index1,
    Index2]));
end;

procedure TText.TagRaise(const TagName: string);
begin
  WCall(['tag', 'raise', TagName]);
end;

procedure TText.TagRaise(const TagName, AboveThis: string);
begin
  WCall(['tag', 'raise', TagName, AboveThis]);
end;

function TText.TagRanges(const TagName: string): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tag', 'ranges', TagName]));
end;

procedure TText.TagRemove(const TagName: string; const Index1: TTkValue);
begin
  WCall(['tag', 'remove', TagName, Index1]);
end;

procedure TText.TagRemove(const TagName: string;
  const Index1, Index2: TTkValue);
begin
  WCall(['tag', 'remove', TagName, Index1, Index2]);
end;

function TText.WindowCGet(const Idx: TTkValue;
  const Option: string): TTkValue;
begin
  Result := WCall(['window', 'cget', Idx, OptionName(Option)]);
end;

function TText.WindowConfigure(const Idx: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := DoConfigure(['window', 'configure', Idx], Pairs);
end;

procedure TText.WindowCreate(const Idx: TTkValue;
  const Pairs: array of TTkValue);
begin
  WCallCat(['window', 'create', Idx], Options(Pairs));
end;

function TText.WindowNames: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['window', 'names']));
end;

procedure TText.YViewPickPlace(const What: array of TTkValue);
begin
  WCallCat(['yview', '-pickplace'], TkArray(What));
end;

{ ---- OptionMenu ---- }

constructor TOptionMenu.Create(AMaster: TMisc; Variable: TVariable;
  const Value: TTkValue; const Values: array of TTkValue);
begin
  Create(AMaster, Variable, Value, Values, TkNone);
end;

constructor TOptionMenu.Create(AMaster: TMisc; Variable: TVariable;
  const Value: TTkValue; const Values: array of TTkValue;
  const Command: TTkValue);

  procedure AddValue(const V: TTkValue);
  var
    SetIt: TSetIt;
    Func: TTkValue;
  begin
    SetIt := TSetIt.Create;
    { the variable Func keeps the object }
    Func := MakeCallback(SetIt);
    SetIt.FVar := Variable;
    SetIt.FValue := V;
    if Command.Kind = tvCallback then
      SetIt.FCallback := Command.Intf as ITkCallback;
    { choosing the entry sets the variable }
    FMenu.AddCommand(['label', V, 'command', Func]);
  end;

var
  N: Integer;
begin
  CreateBare;
  { the button shows the value of the variable }
  Build(AMaster, 'menubutton', ['borderwidth', 2, 'textvariable', Variable,
    'indicatoron', 1, 'relief', 'raised', 'anchor', 'c',
    'highlightthickness', 2]);
  FWidgetName := 'tk_optionMenu';
  FMenu := TMenu.Create(Self, ['name', 'menu', 'tearoff', 0]);
  FMenuName := FMenu.FW;
  AddValue(Value);
  for N := 0 to High(Values) do
    AddValue(Values[N]);
  { a click opens the menu }
  Configure(['menu', FMenu]);
end;

procedure TOptionMenu.DestroyWidget;
begin
  inherited DestroyWidget;
  FMenu := nil;
end;

{ ---- Spinbox ---- }

constructor TSpinbox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TSpinbox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'spinbox', Pairs);
end;

function TSpinbox.BBox(const Idx: TTkValue): TIntArray;
begin
  Result := GetInts(WCall(['bbox', Idx]));
end;

procedure TSpinbox.Delete(const First: TTkValue);
begin
  WCall(['delete', First]);
end;

procedure TSpinbox.Delete(const First, Last: TTkValue);
begin
  WCall(['delete', First, Last]);
end;

function TSpinbox.Get: string;
begin
  Result := WCall(['get']).AsStr;
end;

procedure TSpinbox.ICursor(const Idx: TTkValue);
begin
  WCall(['icursor', Idx]);
end;

function TSpinbox.Identify(X, Y: Integer): string;
begin
  Result := WCall(['identify', X, Y]).AsStr;
end;

function TSpinbox.Index(const Idx: TTkValue): Integer;
begin
  Result := FTk.GetInt(WCall(['index', Idx]));
end;

procedure TSpinbox.Insert(const Idx: TTkValue; const S: string);
begin
  WCall(['insert', Idx, S]);
end;

procedure TSpinbox.Invoke(const Element: string);
begin
  WCall(['invoke', Element]);
end;

function TSpinbox.Scan(const Args: array of TTkValue): TIntArray;
begin
  Result := GetInts(WCallCat(['scan'], TkArray(Args)));
end;

procedure TSpinbox.ScanMark(X: Integer);
begin
  Scan(['mark', X]);
end;

procedure TSpinbox.ScanDragTo(X: Integer);
begin
  Scan(['dragto', X]);
end;

function TSpinbox.Selection(const Args: array of TTkValue): TIntArray;
begin
  Result := GetInts(WCallCat(['selection'], TkArray(Args)));
end;

procedure TSpinbox.SelectionAdjust(const Idx: TTkValue);
begin
  Selection(['adjust', Idx]);
end;

procedure TSpinbox.SelectionClear;
begin
  Selection(['clear']);
end;

function TSpinbox.SelectionElement: string;
begin
  Result := WCall(['selection', 'element']).AsStr;
end;

procedure TSpinbox.SelectionElement(const Element: string);
begin
  WCall(['selection', 'element', Element]);
end;

procedure TSpinbox.SelectionFrom(const Idx: TTkValue);
begin
  Selection(['from', Idx]);
end;

function TSpinbox.SelectionPresent: Boolean;
begin
  Result := FTk.GetBoolean(WCall(['selection', 'present']));
end;

procedure TSpinbox.SelectionRange(const First, Last: TTkValue);
begin
  Selection(['range', First, Last]);
end;

procedure TSpinbox.SelectionTo(const Idx: TTkValue);
begin
  Selection(['to', Idx]);
end;

{ ---- LabelFrame, PanedWindow ---- }

constructor TLabelFrame.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TLabelFrame.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'labelframe', Pairs);
end;

constructor TPanedWindow.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TPanedWindow.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'panedwindow', Pairs);
end;

procedure TPanedWindow.Add(Child: TMisc);
begin
  Add(Child, []);
end;

procedure TPanedWindow.Add(Child: TMisc; const Pairs: array of TTkValue);
begin
  WCallCat(['add', Child], Options(Pairs));
end;

procedure TPanedWindow.Remove(const Child: TTkValue);
begin
  WCall(['forget', Child]);
end;

procedure TPanedWindow.Forget(const Child: TTkValue);
begin
  Remove(Child);
end;

function TPanedWindow.Identify(X, Y: Integer): TTkValue;
begin
  Result := WCall(['identify', X, Y]);
end;

function TPanedWindow.Proxy(const Args: array of TTkValue): TIntArray;
begin
  Result := GetInts(WCallCat(['proxy'], TkArray(Args)));
end;

function TPanedWindow.ProxyCoord: TIntArray;
begin
  Result := Proxy(['coord']);
end;

procedure TPanedWindow.ProxyForget;
begin
  Proxy(['forget']);
end;

procedure TPanedWindow.ProxyPlace(X, Y: Integer);
begin
  Proxy(['place', X, Y]);
end;

function TPanedWindow.Sash(const Args: array of TTkValue): TIntArray;
begin
  Result := GetInts(WCallCat(['sash'], TkArray(Args)));
end;

function TPanedWindow.SashCoord(Idx: Integer): TIntArray;
begin
  Result := Sash(['coord', Idx]);
end;

procedure TPanedWindow.SashMark(Idx: Integer);
begin
  Sash(['mark', Idx]);
end;

procedure TPanedWindow.SashPlace(Idx, X, Y: Integer);
begin
  Sash(['place', Idx, X, Y]);
end;

function TPanedWindow.PaneCGet(Child: TMisc;
  const Option: string): TTkValue;
begin
  Result := WCall(['panecget', Child, '-' + Option]);
end;

function TPanedWindow.PaneConfigure(const Child: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := DoConfigure(['paneconfigure', Child], Pairs);
end;

function TPanedWindow.Panes: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['panes']));
end;

{ ---- Image ---- }

constructor TImage.Create(const ImgType, AName: string; AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  inherited Create;
  Build(ImgType, AName, AMaster, Pairs);
end;

procedure TImage.Build(const ImgType, AName: string; AMaster: TMisc;
  const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
  Args: TTkValueArray;
  NewName: string;
  N: Integer;
begin
  if AMaster = nil then
    AMaster := GetDefaultRoot('create image');
  FTk := AMaster.Tk;
  SetOwner(AMaster);
  NewName := AName;
  if NewName = '' then
  begin
    { a new name if there is none }
    Inc(LastImageId);
    NewName := 'pyimage' + IntToStr(LastImageId);
  end;
  Cnf := TkCnfMerge(Pairs);
  Args := TkArray(['image', 'create', ImgType, NewName]);
  for N := 0 to Cnf.Count - 1 do
    { the options are not converted here }
    Args := TkConcat(Args, ['-' + Cnf.KeyAt(N), Cnf.ValueAt(N)]);
  FTk.CallArray(Args);
  FName := NewName;
end;

destructor TImage.Destroy;
begin
  if FName <> '' then
    { the picture itself goes with the object }
    try
      FTk.Call(['image', 'delete', FName]);
    except
      on ETclError do
        ;
    end;
  inherited Destroy;
end;

function TImage.TclName: string;
begin
  Result := FName;
end;

function TImage.GetItem(const Key: string): TTkValue;
begin
  Result := FTk.Call([FName, 'configure', '-' + Key]);
end;

procedure TImage.SetItem(const Key: string; const Value: TTkValue);
begin
  FTk.Call([FName, 'configure', '-' + Key, Value]);
end;

procedure TImage.Configure(const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
  Args: TTkValueArray;
  Key: string;
  N: Integer;
begin
  Cnf := TkCnfMerge(Pairs);
  Args := TkArray([FName, 'config']);
  for N := 0 to Cnf.Count - 1 do
    { None leaves the option as it is }
    if not Cnf.ValueAt(N).IsNone then
    begin
      Key := Cnf.KeyAt(N);
      if Key[Length(Key)] = '_' then
        SetLength(Key, Length(Key) - 1);
      Args := TkConcat(Args, ['-' + Key, Cnf.ValueAt(N)]);
    end;
  FTk.CallArray(Args);
end;

function TImage.Height: Integer;
begin
  Result := FTk.GetInt(FTk.Call(['image', 'height', FName]));
end;

function TImage.Width: Integer;
begin
  Result := FTk.GetInt(FTk.Call(['image', 'width', FName]));
end;

function TImage.ImageType: string;
begin
  Result := FTk.Call(['image', 'type', FName]).AsStr;
end;

constructor TPhotoImage.Create(AMaster: TMisc;
  const Pairs: array of TTkValue; const AName: string);
begin
  inherited Create('photo', AName, AMaster, Pairs);
end;

procedure TPhotoImage.Blank;
begin
  FTk.Call([FName, 'blank']);
end;

function TPhotoImage.CGet(const Option: string): TTkValue;
begin
  Result := FTk.Call([FName, 'cget', '-' + Option]);
end;

function TPhotoImage.GetItem(const Key: string): TTkValue;
begin
  Result := CGet(Key);
end;

function TPhotoImage.Copy: TPhotoImage;
begin
  { an empty picture with the same owner }
  Result := TPhotoImage.Create(Owner, []);
  FTk.Call([Result, 'copy', FName]);
end;

function TPhotoImage.Zoom(X, Y: Integer): TPhotoImage;
begin
  { one number holds for both directions }
  if Y = 0 then
    Y := X;
  Result := TPhotoImage.Create(Owner, []);
  FTk.Call([Result, 'copy', FName, '-zoom', X, Y]);
end;

function TPhotoImage.Subsample(X, Y: Integer): TPhotoImage;
begin
  if Y = 0 then
    Y := X;
  Result := TPhotoImage.Create(Owner, []);
  FTk.Call([Result, 'copy', FName, '-subsample', X, Y]);
end;

function TPhotoImage.Get(X, Y: Integer): TIntArray;
var
  T: TTkValue;
  N: Integer;
begin
  { red, green and blue }
  T := FTk.SplitList(FTk.Call([FName, 'get', X, Y]));
  Result := nil;
  SetLength(Result, Length(T.Items));
  for N := 0 to High(Result) do
    Result[N] := FTk.GetInt(T.Items[N]);
end;

procedure TPhotoImage.Put(const Data: TTkValue);
begin
  Put(Data, []);
end;

procedure TPhotoImage.Put(const Data: TTkValue;
  const ToCoords: array of Integer);
var
  Args: TTkValueArray;
  N: Integer;
begin
  Args := TkArray([FName, 'put', Data]);
  { the place in the picture, or else at the top left }
  if Length(ToCoords) > 0 then
    Args := TkConcat(Args, ['-to']);
  for N := 0 to High(ToCoords) do
    Args := TkConcat(Args, [ToCoords[N]]);
  FTk.CallArray(Args);
end;

procedure TPhotoImage.WriteFile(const FileName, Format: string);
begin
  WriteFile(FileName, Format, []);
end;

procedure TPhotoImage.WriteFile(const FileName, Format: string;
  const FromCoords: array of Integer);
var
  Args: TTkValueArray;
  N: Integer;
begin
  Args := TkArray([FName, 'write', FileName]);
  if Format <> '' then
    Args := TkConcat(Args, ['-format', Format]);
  if Length(FromCoords) > 0 then
    Args := TkConcat(Args, ['-from']);
  for N := 0 to High(FromCoords) do
    Args := TkConcat(Args, [FromCoords[N]]);
  FTk.CallArray(Args);
end;

function TPhotoImage.TransparencyGet(X, Y: Integer): Boolean;
begin
  Result := FTk.GetBoolean(FTk.Call([FName, 'transparency', 'get', X, Y]));
end;

procedure TPhotoImage.TransparencySet(X, Y: Integer; Flag: Boolean);
begin
  FTk.Call([FName, 'transparency', 'set', X, Y, Flag]);
end;

constructor TBitmapImage.Create(AMaster: TMisc;
  const Pairs: array of TTkValue; const AName: string);
begin
  inherited Create('bitmap', AName, AMaster, Pairs);
end;

initialization
  FileDatas := TFPList.Create;

finalization
  while FileDatas.Count > 0 do
  begin
    { handlers of files that were not deleted }
    TFileData(FileDatas.Last).Free;
    FileDatas.Delete(FileDatas.Count - 1);
  end;
  FileDatas.Free;
  { an error that no main loop has raised }
  ExcInCmd.Free;

end.
