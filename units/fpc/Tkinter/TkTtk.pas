unit TkTtk;

{ TkTtk - Free Pascal port of Python's tkinter.ttk: the themed widgets of Tk.

  Translated from CPython 3.12, Lib/tkinter/ttk.py, in that order. The
  header of the unit Tkinter says how names, options, handlers and
  ownership work; it holds for this unit too.

  Many classes are called like those of Tkinter. The unit that comes last
  in the uses clause wins, and Tkinter.TButton and TkTtk.TButton are always
  clear.

  Adaptations:
  - Python's lists and dicts of a style are TkTuple and TkDict:
      Style.Map('TButton', ['foreground', TkTuple([
        TkTuple(['pressed', 'red']), TkTuple(['active', 'blue'])])]);
    A layout is a tuple of (name, dict), with 'children' in the dict.
  - configure, map, tab, heading, item and the like take [] for all
    values, one name for one value, and pairs to set values. Results are
    dicts, a value, or TkNone.
  - Python's classes with two bases, as ttk.Entry(Widget, tkinter.Entry),
    have the base of Tkinter, and Identify, Instate and State again.
  - Treeview.set() is SetCell, RowValues and Cell; next() and prev() are
    NextItem and PrevItem; Panedwindow and Labelframe are the only names
    of those classes that differ from Python's aliases by case, so there
    is one of each.
  - tclobjs_to_py is TclObjsToPy. LabeledScale.value is Value. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Tkinter;

type
  { tkinter.ttk.Style. It belongs to its master, as a widget does. }
  TStyle = class(TTkObject)
  private
    FMaster: TMisc;
    FTk: TTkApp;
  public
    constructor Create(AMaster: TMisc = nil);
    function TclName: string; override;
    function Configure(const Style: string;
      const Pairs: array of TTkValue): TTkValue;
    function Map(const Style: string;
      const Pairs: array of TTkValue): TTkValue;
    { State: a tuple of names, or TkNone }
    function Lookup(const Style, Option: string): TTkValue;
    function Lookup(const Style, Option: string;
      const State, Default: TTkValue): TTkValue;
    function Layout(const Style: string): TTkValue;
    { an empty tuple: no layout }
    procedure Layout(const Style: string; const Spec: TTkValue);
    { EType: 'image', 'from' or 'vsapi' }
    procedure ElementCreate(const ElementName, EType: string;
      const Args, Pairs: array of TTkValue);
    function ElementNames: TStringArray;
    function ElementOptions(const ElementName: string): TStringArray;
    { Settings: a dict of a style and a dict, or TkNone }
    procedure ThemeCreate(const ThemeName, Parent: string;
      const Settings: TTkValue);
    procedure ThemeSettings(const ThemeName: string;
      const Settings: TTkValue);
    function ThemeNames: TStringArray;
    function ThemeUse: string;
    procedure ThemeUse(const ThemeName: string);
    property Master: TMisc read FMaster;
    property Tk: TTkApp read FTk;
  end;

  { tkinter.ttk.Widget }
  TTtkWidget = class(TWidget)
  public
    function Identify(X, Y: Integer): string;
    { instate(): True if the widget is in the states; '!pressed' is the
      opposite }
    function Instate(const States: array of string): Boolean;
    { calls Callback in that case }
    function Instate(const States: array of string;
      const Callback: TTkValue): Boolean;
    { the states, or the changed ones }
    function State: TStringArray;
    function State(const States: array of string): TStringArray;
  end;

  TButton = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Invoke: TTkValue;
  end;

  TCheckbutton = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Invoke: TTkValue;
  end;

  TEntry = class(Tkinter.TEntry)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Identify(X, Y: Integer): string;
    { instate(): True if the widget is in the states; '!pressed' is the
      opposite }
    function Instate(const States: array of string): Boolean;
    { calls Callback in that case }
    function Instate(const States: array of string;
      const Callback: TTkValue): Boolean;
    { the states, or the changed ones }
    function State: TStringArray;
    function State(const States: array of string): TStringArray;
    function BBox(const Idx: TTkValue): TIntArray;
    function Validate: Boolean;
  end;

  TCombobox = class(TEntry)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    { -1: the text is none of the values }
    function Current: Integer;
    procedure Current(NewIndex: Integer);
    procedure SetValue(const Value: TTkValue);
  end;

  TFrame = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TLabel = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TLabelFrame = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TMenubutton = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TNotebook = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Add(Child: TMisc);
    procedure Add(Child: TMisc; const Pairs: array of TTkValue);
    procedure Forget(const TabId: TTkValue);
    procedure Hide(const TabId: TTkValue);
    function Index(const TabId: TTkValue): Integer;
    procedure Insert(const Pos: TTkValue; Child: TMisc;
      const Pairs: array of TTkValue);
    { the path name of the open tab }
    function Select: string;
    procedure Select(const TabId: TTkValue);
    function Tab(const TabId: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    function Tabs: TStringArray;
    procedure EnableTraversal;
  end;

  TPanedWindow = class(Tkinter.TPanedWindow)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Identify(X, Y: Integer): string;
    { instate(): True if the widget is in the states; '!pressed' is the
      opposite }
    function Instate(const States: array of string): Boolean;
    { calls Callback in that case }
    function Instate(const States: array of string;
      const Callback: TTkValue): Boolean;
    { the states, or the changed ones }
    function State: TStringArray;
    function State(const States: array of string): TStringArray;
    procedure Insert(const Pos: TTkValue; Child: TMisc;
      const Pairs: array of TTkValue);
    function Pane(const APane: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    function SashPos(Idx: Integer): Integer;
    function SashPos(Idx, NewPos: Integer): Integer;
  end;

  TProgressbar = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Start;
    procedure Start(Interval: Integer);
    procedure Step;
    procedure Step(Amount: Double);
    procedure Stop;
  end;

  TRadiobutton = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Invoke: TTkValue;
  end;

  TScale = class(Tkinter.TScale)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Identify(X, Y: Integer): string;
    { instate(): True if the widget is in the states; '!pressed' is the
      opposite }
    function Instate(const States: array of string): Boolean;
    { calls Callback in that case }
    function Instate(const States: array of string;
      const Callback: TTkValue): Boolean;
    { the states, or the changed ones }
    function State: TStringArray;
    function State(const States: array of string): TStringArray;
    procedure Configure(const Pairs: array of TTkValue); override;
    function Get: Double;
    function Get(X, Y: Integer): Double;
  end;

  TScrollbar = class(Tkinter.TScrollbar)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Identify(X, Y: Integer): string;
    { instate(): True if the widget is in the states; '!pressed' is the
      opposite }
    function Instate(const States: array of string): Boolean;
    { calls Callback in that case }
    function Instate(const States: array of string;
      const Callback: TTkValue): Boolean;
    { the states, or the changed ones }
    function State: TStringArray;
    function State(const States: array of string): TStringArray;
  end;

  TSeparator = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TSizegrip = class(TTtkWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  TSpinbox = class(TEntry)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure SetValue(const Value: TTkValue);
  end;

  TTreeview = class(TXYViewWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Identify(X, Y: Integer): string;
    { instate(): True if the widget is in the states; '!pressed' is the
      opposite }
    function Instate(const States: array of string): Boolean;
    { calls Callback in that case }
    function Instate(const States: array of string;
      const Callback: TTkValue): Boolean;
    { the states, or the changed ones }
    function State: TStringArray;
    function State(const States: array of string): TStringArray;
    function BBox(const ItemId: TTkValue): TIntArray;
    function BBox(const ItemId, Column: TTkValue): TIntArray;
    function GetChildren(const ItemId: string = ''): TStringArray;
    procedure SetChildren(const ItemId: string;
      const NewChildren: array of TTkValue);
    function Column(const AColumn: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    procedure Delete(const ItemIds: array of TTkValue);
    procedure Detach(const ItemIds: array of TTkValue);
    function Exists(const ItemId: TTkValue): Boolean;
    function FocusItem: string;
    procedure FocusItem(const ItemId: TTkValue);
    function Heading(const AColumn: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    function IdentifyPart(const Component: string; X, Y: Integer): string;
    function IdentifyRow(Y: Integer): string;
    function IdentifyColumn(X: Integer): string;
    function IdentifyRegion(X, Y: Integer): string;
    function IdentifyElement(X, Y: Integer): string;
    function Index(const ItemId: TTkValue): Integer;
    { The result is the name of the new item. }
    function Insert(const Parent: string; const Idx: TTkValue;
      const Pairs: array of TTkValue): string;
    function Insert(const Parent: string; const Idx: TTkValue;
      const Iid: string; const Pairs: array of TTkValue): string;
    function Item(const AItem: TTkValue;
      const Pairs: array of TTkValue): TTkValue;
    procedure Move(const ItemId: TTkValue; const Parent: string;
      const Idx: TTkValue);
    procedure Reattach(const ItemId: TTkValue; const Parent: string;
      const Idx: TTkValue);
    function NextItem(const ItemId: TTkValue): string;
    function Parent(const ItemId: TTkValue): string;
    function PrevItem(const ItemId: TTkValue): string;
    procedure See(const ItemId: TTkValue);
    function Selection: TStringArray;
    procedure SelectionSet(const ItemIds: array of TTkValue);
    procedure SelectionAdd(const ItemIds: array of TTkValue);
    procedure SelectionRemove(const ItemIds: array of TTkValue);
    procedure SelectionToggle(const ItemIds: array of TTkValue);
    { set(item): a dict of the columns }
    function RowValues(const ItemId: TTkValue): TTkValue;
    { set(item, column) }
    function Cell(const ItemId, AColumn: TTkValue): TTkValue;
    { set(item, column, value) }
    procedure SetCell(const ItemId, AColumn, Value: TTkValue);
    function TagBind(const TagName, Sequence: string;
      const Callback: TTkValue): string;
    function TagConfigure(const TagName: string;
      const Pairs: array of TTkValue): TTkValue;
    { the items with a tag }
    function TagHas(const TagName: string): TStringArray;
    function TagHas(const TagName: string; const ItemId: TTkValue): Boolean;
  end;

  { tkinter.ttk.LabeledScale: a scale that shows its value }
  TLabeledScale = class(TFrame)
  private
    FLabelTop: Boolean;
    FVariable: TVariable;
    FLastValid: Double;
    FLabel: TLabel;
    FScale: TScale;
    FTraceCb: string;
    procedure Adjust;
    procedure AdjustLabel;
    function GetValue: Double;
    procedure PutValue(V: Double);
    procedure DropTrace;
  protected
    procedure CloseWindow; override;
  public
    { Variable nil: a new TIntVar. Pairs may have 'compound', 'top' or
      'bottom', for the side of the label. }
    constructor Create(AMaster: TMisc; Variable: TVariable;
      const FromValue, ToValue: TTkValue; const Pairs: array of TTkValue);
    procedure DestroyWidget; override;
    property LabelWidget: TLabel read FLabel;
    property ScaleWidget: TScale read FScale;
    property Value: Double read GetValue write PutValue;
  end;

  { tkinter.ttk.OptionMenu }
  TOptionMenu = class(TMenubutton)
  private
    FMenu: Tkinter.TMenu;
    FVariable: TVariable;
    FCallback: TTkValue;
    procedure Chosen(const Args: array of TTkValue);
  public
    { Pairs may have 'command', 'style' and 'direction'. Default TkNone
      leaves the variable as it is. }
    constructor Create(AMaster: TMisc; Variable: TVariable;
      const Default: TTkValue; const Values: array of TTkValue;
      const Pairs: array of TTkValue);
    procedure SetMenu(const Default: TTkValue;
      const Values: array of TTkValue);
    property Menu: Tkinter.TMenu read FMenu;
  end;

{ _format_optdict, _format_mapdict, _format_elemcreate, _format_layoutlist,
  _script_from_settings }
function TtkFormatOptDict(const D: TTkValue; Script: Boolean = False;
  const Ignore: string = ''): TTkValueArray;
function TtkFormatMapDict(const D: TTkValue;
  Script: Boolean = False): TTkValueArray;
function TtkFormatElemCreate(const EType: string; Script: Boolean;
  const Args: array of TTkValue; const Kw: TTkValue;
  out Opts: TTkValueArray): string;
function TtkFormatLayoutList(const Layout: TTkValue; Indent: Integer = 0;
  IndentSize: Integer = 2): string;
function TtkScriptFromSettings(const Settings: TTkValue): string;
{ _tclobj_to_py and tclobjs_to_py }
function TclObjToPy(const V: TTkValue): TTkValue;
function TclObjsToPy(const D: TTkValue): TTkValue;

implementation

{ ---- Formatting ---- }

function FormatOptValue(const V: TTkValue; Script: Boolean): TTkValue;
begin
  { a text for a Tcl script, or a value for a call }
  if Script then
    Result := TkStringify(V)
  else if V.Kind = tvTuple then
    Result := TkJoin(V)
  else
    Result := V;
end;

procedure Append(var A: TTkValueArray; const V: TTkValue);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := V;
end;

function JoinTexts(const A: array of TTkValue): string;
var
  N: Integer;
begin
  Result := '';
  for N := 0 to High(A) do
  begin
    if N > 0 then
      Result := Result + ' ';
    Result := Result + A[N].AsStr;
  end;
end;

function JoinStates(const States: array of string): string;
var
  N: Integer;
begin
  Result := '';
  for N := 0 to High(States) do
  begin
    if N > 0 then
      Result := Result + ' ';
    Result := Result + States[N];
  end;
end;

function TtkFormatOptDict(const D: TTkValue; Script: Boolean;
  const Ignore: string): TTkValueArray;
var
  N: Integer;
  V: TTkValue;
begin
  Result := nil;
  { each option becomes -name and its value }
  for N := 0 to D.Count - 1 do
    if (Ignore = '') or (D.KeyAt(N) <> Ignore) then
    begin
      Append(Result, '-' + D.KeyAt(N));
      V := D.ValueAt(N);
      { an option without a value is a question }
      if not V.IsNone then
        Append(Result, FormatOptValue(V, Script));
    end;
end;

{ _mapdict_values: for each (*state, value) the states and the value }
function MapDictValues(const Items: array of TTkValue): TTkValue;
var
  N, M: Integer;
  Res: TTkValueArray;
  State: string;
begin
  Res := nil;
  for N := 0 to High(Items) do
  begin
    State := '';
    { all but the last are states }
    for M := 0 to High(Items[N].Items) - 1 do
    begin
      if M > 0 then
        State := State + ' ';
      State := State + Items[N].Items[M].AsStr;
    end;
    Append(Res, State);
    M := High(Items[N].Items);
    { the last is the value for these states }
    if not Items[N].Items[M].IsNone then
      Append(Res, Items[N].Items[M]);
  end;
  Result := TkTuple(Res);
end;

function TtkFormatMapDict(const D: TTkValue;
  Script: Boolean): TTkValueArray;
var
  N: Integer;
begin
  Result := nil;
  for N := 0 to D.Count - 1 do
  begin
    { the option, then its states and values as one list }
    Append(Result, '-' + D.KeyAt(N));
    Append(Result, FormatOptValue(MapDictValues(D.ValueAt(N).Items),
      Script));
  end;
end;

function TtkFormatElemCreate(const EType: string; Script: Boolean;
  const Args: array of TTkValue; const Kw: TTkValue;
  out Opts: TTkValueArray): string;
var
  Rest: TTkValueArray;
  N, First: Integer;
begin
  Result := '';
  Opts := nil;
  if (EType = 'image') or (EType = 'vsapi') then
  begin
    { the name of the picture, and for vsapi also the part }
    First := 1;
    Result := Args[0].AsStr;
    if EType = 'vsapi' then
    begin
      First := 2;
      Result := Result + ' ' + Args[1].AsStr;
    end;
    Rest := nil;
    for N := First to High(Args) do
      Append(Rest, Args[N]);
    { pictures or parts for single states }
    Result := Result + ' ' + TkJoin(MapDictValues(Rest));
    Opts := TtkFormatOptDict(Kw, Script);
  end
  else if EType = 'from' then
  begin
    { the name of the theme, perhaps with the name of the element }
    Result := Args[0].AsStr;
    if Length(Args) > 1 then
      Append(Opts, FormatOptValue(Args[1], Script));
  end;
  if Script then
    { the braces keep it one word in a script }
    Result := '{' + Result + '}';
end;

function LayoutLines(const Layout: TTkValue; var Indent: Integer;
  IndentSize: Integer): string;
var
  N: Integer;
  Opts: TTkValue;
  Fopts, Head, Inner: string;

  { adds a line; a line end only between two lines }
  procedure Line(const S: string);
  begin
    if Result <> '' then
      Result := Result + #10;
    Result := Result + S;
  end;

begin
  Result := '';
  for N := 0 to High(Layout.Items) do
  begin
    { the second part may be None }
    Opts := Layout.Items[N].Items[1];
    if Opts.Kind <> tvDict then
      Opts := TkDict([]);
    { the children are written below, not here }
    Fopts := JoinTexts(TtkFormatOptDict(Opts, True, 'children'));
    Head := StringOfChar(' ', Indent) + Layout.Items[N].Items[0].AsStr;
    if Fopts <> '' then
      Head := Head + ' ' + Fopts;
    if Opts.HasKey('children') then
    begin
      Line(Head + ' -children {');
      Indent := Indent + IndentSize;
      { the elements inside, indented more }
      Inner := LayoutLines(Opts['children'], Indent, IndentSize);
      Line(Inner);
      Indent := Indent - IndentSize;
      Line(StringOfChar(' ', Indent) + '}');
    end
    else
      Line(Head);
  end;
end;

function TtkFormatLayoutList(const Layout: TTkValue;
  Indent, IndentSize: Integer): string;
begin
  { Indent is a copy here, so it can be changed }
  Result := LayoutLines(Layout, Indent, IndentSize);
end;

function TtkScriptFromSettings(const Settings: TTkValue): string;
var
  N, M: Integer;
  Name, S, EType: string;
  Opts, E, Kw: TTkValue;
  Args, ElemOpts: TTkValueArray;

  { adds a line to the script }
  procedure Line(const T: string);
  begin
    if Result <> '' then
      Result := Result + #10;
    Result := Result + T;
  end;

begin
  Result := '';
  { one style or element after the other }
  for N := 0 to Settings.Count - 1 do
  begin
    Name := Settings.KeyAt(N);
    Opts := Settings.ValueAt(N);
    if Opts.HasKey('configure') and Opts['configure'].AsBool then
      Line('ttk::style configure ' + Name + ' ' +
        JoinTexts(TtkFormatOptDict(Opts['configure'], True)) + ';');
    if Opts.HasKey('map') and Opts['map'].AsBool then
      Line('ttk::style map ' + Name + ' ' +
        JoinTexts(TtkFormatMapDict(Opts['map'], True)) + ';');
    if Opts.HasKey('layout') then
    begin
      if Opts['layout'].AsBool then
        S := TtkFormatLayoutList(Opts['layout'])
      { an empty layout needs some word }
      else
        S := 'null';
      Line('ttk::style layout ' + Name + ' {' + #10 + S + #10 + '}');
    end;
    if Opts.HasKey('element create') and
      Opts['element create'].AsBool then
    begin
      E := Opts['element create'];
      EType := E.Items[0].AsStr;
      Args := nil;
      { the arguments end where the options begin }
      M := 1;
      while (M < Length(E.Items)) and (E.Items[M].Kind <> tvDict) do
      begin
        Append(Args, E.Items[M]);
        Inc(M);
      end;
      Kw := TkDict([]);
      if M < Length(E.Items) then
        Kw := E.Items[M];
      S := TtkFormatElemCreate(EType, True, Args, Kw, ElemOpts);
      Line('ttk::style element create ' + Name + ' ' + EType + ' ' + S +
        ' ' + JoinTexts(ElemOpts));
    end;
  end;
end;

{ ---- Results ---- }

function ObjTypeName(const V: TTkValue): string;
begin
  if V.Kind = tvObj then
    Result := (V.Intf as ITclObj).TypeName
  else
    Result := '';
end;

{ _list_from_statespec: tuples of the states and the value }
function ListFromStateSpec(const T: TTkValue): TTkValue;
var
  N, M: Integer;
  State, V, One: TTkValue;
  Word: string;
begin
  { a single value without states }
  if T.Kind = tvStr then
    Exit(T);
  Result := TkTuple([]);
  for N := 0 to Length(T.Items) div 2 - 1 do
  begin
    { states and value take turns }
    State := T.Items[2 * N];
    V := T.Items[2 * N + 1];
    if V.Kind = tvObj then
      V := V.AsStr;
    One := TkTuple([]);
    if State.Kind = tvTuple then
      { the states come as a list, or as one text with blanks }
      for M := 0 to High(State.Items) do
        Append(TTkValueArray(One.Items), State.Items[M])
    else if State.Kind in [tvStr, tvObj] then
    begin
      for Word in State.AsStr.Split([' ', #9, #10],
        TStringSplitOptions.ExcludeEmpty) do
        Append(TTkValueArray(One.Items), Word);
    end
    else
      Append(TTkValueArray(One.Items), State);
    { the value stands at the end }
    Append(TTkValueArray(One.Items), V);
    Append(TTkValueArray(Result.Items), One);
  end;
end;

{ _list_from_layouttuple }
function ListFromLayout(Tk: TTkApp; const Given: TTkValue): TTkValue;
var
  L, Opts, V: TTkValue;
  N: Integer;
  Name, Opt: string;
begin
  { a flat list: a name, its options, the next name, and so on }
  L := Tk.SplitList(Given);
  Result := TkTuple([]);
  N := 0;
  while N < Length(L.Items) do
  begin
    Name := L.Items[N].AsStr;
    Opts := TkDict([]);
    { options follow as long as there is a minus sign }
    Inc(N);
    while N < Length(L.Items) do
    begin
      Opt := L.Items[N].AsStr;
      if Copy(Opt, 1, 1) <> '-' then
        Break;
      System.Delete(Opt, 1, 1);
      V := L.Items[N + 1];
      Inc(N, 2);
      { the elements inside have the same form }
      if Opt = 'children' then
        V := ListFromLayout(Tk, V);
      Opts.Put(Opt, V);
    end;
    Append(TTkValueArray(Result.Items), TkTuple([Name, Opts]));
  end;
end;

{ _convert_stringval: an int if it is the text of one }
function ConvertStringVal(const V: TTkValue): TTkValue;
var
  N: Int64;
  S: string;
begin
  S := V.AsStr;
  { only decimal numbers, not the other forms that Pascal knows }
  if (Trim(S) <> '') and (Trim(S)[1] in ['0'..'9', '+', '-']) and
    TryStrToInt64(Trim(S), N) then
    Result := N
  else
    Result := S;
end;

function TclObjToPy(const V: TTkValue): TTkValue;
var
  N: Integer;
begin
  Result := V;
  if (V.Kind = tvTuple) and (V.Items <> nil) then
  begin
    { a list of states and values }
    if ObjTypeName(V.Items[0]) = 'StateSpec' then
      Exit(ListFromStateSpec(V));
    { a copy, so that V keeps its items }
    Result := TkTuple(V.Items);
    for N := 0 to High(Result.Items) do
      Result.Items[N] := ConvertStringVal(Result.Items[N]);
  end
  { other Tcl objects by their text }
  else if V.Kind = tvObj then
    Result := ConvertStringVal(V);
end;

function TclObjsToPy(const D: TTkValue): TTkValue;
var
  N: Integer;
begin
  Result := TkDict([]);
  for N := 0 to D.Count - 1 do
    Result.Put(D.KeyAt(N), TclObjToPy(D.ValueAt(N)));
end;

{ kw with kw[query_opt] = None }
function QueryDict(const Pairs: array of TTkValue): TTkValue;
begin
  { a single name asks for the value of this option }
  if (Length(Pairs) = 1) and (Pairs[0].Kind = tvStr) then
    Result := TkDict([Pairs[0], TkNone])
  else
    Result := TkCnfMerge(Pairs);
end;

function ValOrDict(Tk: TTkApp; const Pairs,
  Args: array of TTkValue): TTkValue;
var
  Opts: TTkValueArray;
begin
  Opts := TtkFormatOptDict(QueryDict(Pairs));
  { an even number of parts sets options, or asks for all of them }
  Result := Tk.CallArray(TkConcat(Args, Opts));
  { one option without a value: the answer is that value }
  if not Odd(Length(Opts)) then
    Result := TclObjsToPy(TkSplitDict(Tk, Result));
end;

function DefaultMaster(AMaster: TMisc): TMisc;
begin
  Result := AMaster;
  if Result = nil then
    Result := GetDefaultRoot;
end;

{ ---- Style ---- }

constructor TStyle.Create(AMaster: TMisc);
begin
  inherited Create;
  FMaster := DefaultMaster(AMaster);
  { the style lives as long as its master }
  FTk := FMaster.Tk;
  SetOwner(FMaster);
end;

function TStyle.TclName: string;
begin
  Result := 'ttk::style';
end;

function TStyle.Configure(const Style: string;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := ValOrDict(FTk, Pairs, ['ttk::style', 'configure', Style]);
  { nothing to report }
  if (Result.Kind = tvDict) and (Result.Count = 0) then
    Result := TkNone;
end;

function TStyle.Map(const Style: string;
  const Pairs: array of TTkValue): TTkValue;
var
  D: TTkValue;
  N: Integer;
begin
  { a question for one option }
  if (Length(Pairs) = 1) and (Pairs[0].Kind = tvStr) then
    Exit(ListFromStateSpec(FTk.SplitList(FTk.Call(['ttk::style', 'map',
      Style, '-' + Pairs[0].S]))));
  { all options, or new settings }
  D := TkSplitDict(FTk, FTk.CallArray(TkConcat(['ttk::style', 'map',
    Style], TtkFormatMapDict(TkCnfMerge(Pairs)))));
  Result := TkDict([]);
  for N := 0 to D.Count - 1 do
    Result.Put(D.KeyAt(N),
      ListFromStateSpec(FTk.SplitList(D.ValueAt(N))));
end;

function TStyle.Lookup(const Style, Option: string): TTkValue;
begin
  Result := Lookup(Style, Option, TkNone, TkNone);
end;

function TStyle.Lookup(const Style, Option: string;
  const State, Default: TTkValue): TTkValue;
begin
  Result := FTk.Call(['ttk::style', 'lookup', Style, '-' + Option,
    JoinTexts(State.Items), Default]);
end;

function TStyle.Layout(const Style: string): TTkValue;
begin
  { Tk writes the layout as a list }
  Result := ListFromLayout(FTk, FTk.Call(['ttk::style', 'layout', Style]));
end;

procedure TStyle.Layout(const Style: string; const Spec: TTkValue);
var
  Text: string;
begin
  if Spec.AsBool then
    Text := TtkFormatLayoutList(Spec)
  else
    { could be any other word, but by default a layout is not empty }
    Text := 'null';
  FTk.Call(['ttk::style', 'layout', Style, Text]);
end;

procedure TStyle.ElementCreate(const ElementName, EType: string;
  const Args, Pairs: array of TTkValue);
var
  Spec: string;
  Opts: TTkValueArray;
begin
  Spec := TtkFormatElemCreate(EType, False, Args, TkCnfMerge(Pairs), Opts);
  FTk.CallArray(TkConcat(['ttk::style', 'element', 'create', ElementName,
    EType, Spec], Opts));
end;

function StripMinus(const A: TStringArray): TStringArray;
var
  N: Integer;
begin
  Result := A;
  { more than one minus sign is possible }
  for N := 0 to High(Result) do
    while Copy(Result[N], 1, 1) = '-' do
      System.Delete(Result[N], 1, 1);
end;

function TStyle.ElementNames: TStringArray;
begin
  Result := StripMinus(FTk.SplitStrings(FTk.Call(['ttk::style', 'element',
    'names'])));
end;

function TStyle.ElementOptions(const ElementName: string): TStringArray;
begin
  Result := StripMinus(FTk.SplitStrings(FTk.Call(['ttk::style', 'element',
    'options', ElementName])));
end;

procedure TStyle.ThemeCreate(const ThemeName, Parent: string;
  const Settings: TTkValue);
var
  Script: string;
begin
  { the settings run as a script while the theme is made }
  Script := TtkScriptFromSettings(Settings);
  if Parent <> '' then
    FTk.Call(['ttk::style', 'theme', 'create', ThemeName, '-parent',
      Parent, '-settings', Script])
  else
    FTk.Call(['ttk::style', 'theme', 'create', ThemeName, '-settings',
      Script]);
end;

procedure TStyle.ThemeSettings(const ThemeName: string;
  const Settings: TTkValue);
begin
  FTk.Call(['ttk::style', 'theme', 'settings', ThemeName,
    TtkScriptFromSettings(Settings)]);
end;

function TStyle.ThemeNames: TStringArray;
begin
  Result := FTk.SplitStrings(FTk.Call(['ttk::style', 'theme', 'names']));
end;

function TStyle.ThemeUse: string;
begin
  { reads the variable, as older versions have no command for it }
  Result := FTk.Eval('return $ttk::currentTheme');
end;

procedure TStyle.ThemeUse(const ThemeName: string);
begin
  { also tells the widgets about the change }
  FTk.Call(['ttk::setTheme', ThemeName]);
end;

{ ---- Widget ---- }

function DoIdentify(W: TMisc; X, Y: Integer): string;
begin
  Result := W.Tk.Call([W, 'identify', X, Y]).AsStr;
end;

function DoInstate(W: TMisc; const States: array of string): Boolean;
begin
  Result := W.Tk.GetBoolean(W.Tk.Call([W, 'instate', JoinStates(States)]));
end;

function DoState(W: TMisc): TStringArray;
begin
  Result := W.Tk.SplitStrings(W.Tk.Call([W, 'state']).AsStr);
end;

function DoState(W: TMisc; const States: array of string): TStringArray;
begin
  Result := W.Tk.SplitStrings(W.Tk.Call([W, 'state',
    JoinStates(States)]).AsStr);
end;

function TTtkWidget.Identify(X, Y: Integer): string;
begin
  Result := DoIdentify(Self, X, Y);
end;

function TTtkWidget.Instate(const States: array of string): Boolean;
begin
  Result := DoInstate(Self, States);
end;

function TTtkWidget.Instate(const States: array of string;
  const Callback: TTkValue): Boolean;
begin
  Result := DoInstate(Self, States);
  { the callback runs only if the states are right }
  if Result and (Callback.Kind = tvCallback) then
    (Callback.Intf as ITkCallback).Invoke(nil);
end;

function TTtkWidget.State: TStringArray;
begin
  Result := DoState(Self);
end;

function TTtkWidget.State(const States: array of string): TStringArray;
begin
  Result := DoState(Self, States);
end;

constructor TButton.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TButton.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  { without the commands of the classic widget }
  CreateBare;
  Build(AMaster, 'ttk::button', Pairs);
end;

function TButton.Invoke: TTkValue;
begin
  Result := WCall(['invoke']);
end;

constructor TCheckbutton.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TCheckbutton.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::checkbutton', Pairs);
end;

function TCheckbutton.Invoke: TTkValue;
begin
  Result := WCall(['invoke']);
end;

{ ---- Entry, Combobox ---- }

constructor TEntry.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TEntry.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  { the widget is a classic entry with another Tcl command }
  Build(AMaster, 'ttk::entry', Pairs);
end;

function TEntry.Identify(X, Y: Integer): string;
begin
  Result := DoIdentify(Self, X, Y);
end;

function TEntry.Instate(const States: array of string): Boolean;
begin
  Result := DoInstate(Self, States);
end;

function TEntry.Instate(const States: array of string;
  const Callback: TTkValue): Boolean;
begin
  Result := DoInstate(Self, States);
  if Result and (Callback.Kind = tvCallback) then
    (Callback.Intf as ITkCallback).Invoke(nil);
end;

function TEntry.State: TStringArray;
begin
  Result := DoState(Self);
end;

function TEntry.State(const States: array of string): TStringArray;
begin
  Result := DoState(Self, States);
end;

function TEntry.BBox(const Idx: TTkValue): TIntArray;
begin
  Result := GetInts(WCall(['bbox', Idx]));
end;

function TEntry.Validate: Boolean;
begin
  Result := FTk.GetBoolean(WCall(['validate']));
end;

constructor TCombobox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TCombobox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::combobox', Pairs);
end;

function TCombobox.Current: Integer;
var
  Res: TTkValue;
begin
  Res := WCall(['current']);
  { Tk 9 has an empty text where there is no item }
  if Res.AsStr = '' then
    Exit(-1);
  Result := FTk.GetInt(Res);
end;

procedure TCombobox.Current(NewIndex: Integer);
begin
  WCall(['current', NewIndex]);
end;

procedure TCombobox.SetValue(const Value: TTkValue);
begin
  WCall(['set', Value]);
end;

constructor TFrame.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TFrame.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::frame', Pairs);
end;

constructor TLabel.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TLabel.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::label', Pairs);
end;

constructor TLabelFrame.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TLabelFrame.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::labelframe', Pairs);
end;

constructor TMenubutton.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TMenubutton.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::menubutton', Pairs);
end;

{ ---- Notebook ---- }

constructor TNotebook.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TNotebook.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::notebook', Pairs);
end;

procedure TNotebook.Add(Child: TMisc);
begin
  Add(Child, []);
end;

procedure TNotebook.Add(Child: TMisc; const Pairs: array of TTkValue);
begin
  WCallCat(['add', Child], TtkFormatOptDict(TkCnfMerge(Pairs)));
end;

procedure TNotebook.Forget(const TabId: TTkValue);
begin
  WCall(['forget', TabId]);
end;

procedure TNotebook.Hide(const TabId: TTkValue);
begin
  WCall(['hide', TabId]);
end;

function TNotebook.Index(const TabId: TTkValue): Integer;
begin
  Result := FTk.GetInt(WCall(['index', TabId]));
end;

procedure TNotebook.Insert(const Pos: TTkValue; Child: TMisc;
  const Pairs: array of TTkValue);
begin
  WCallCat(['insert', Pos, Child], TtkFormatOptDict(TkCnfMerge(Pairs)));
end;

function TNotebook.Select: string;
begin
  Result := WCall(['select']).AsStr;
end;

procedure TNotebook.Select(const TabId: TTkValue);
begin
  WCall(['select', TabId]);
end;

function TNotebook.Tab(const TabId: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := ValOrDict(FTk, Pairs, [Self, 'tab', TabId]);
end;

function TNotebook.Tabs: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tabs']));
end;

procedure TNotebook.EnableTraversal;
begin
  { Ctrl+Tab and the like change the page }
  FTk.Call(['ttk::notebook::enableTraversal', FW]);
end;

{ ---- Panedwindow, Progressbar, Radiobutton ---- }

constructor TPanedWindow.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TPanedWindow.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::panedwindow', Pairs);
end;

function TPanedWindow.Identify(X, Y: Integer): string;
begin
  Result := DoIdentify(Self, X, Y);
end;

function TPanedWindow.Instate(const States: array of string): Boolean;
begin
  Result := DoInstate(Self, States);
end;

function TPanedWindow.Instate(const States: array of string;
  const Callback: TTkValue): Boolean;
begin
  Result := DoInstate(Self, States);
  if Result and (Callback.Kind = tvCallback) then
    (Callback.Intf as ITkCallback).Invoke(nil);
end;

function TPanedWindow.State: TStringArray;
begin
  Result := DoState(Self);
end;

function TPanedWindow.State(const States: array of string): TStringArray;
begin
  Result := DoState(Self, States);
end;

procedure TPanedWindow.Insert(const Pos: TTkValue; Child: TMisc;
  const Pairs: array of TTkValue);
begin
  WCallCat(['insert', Pos, Child], TtkFormatOptDict(TkCnfMerge(Pairs)));
end;

function TPanedWindow.Pane(const APane: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := ValOrDict(FTk, Pairs, [Self, 'pane', APane]);
end;

function TPanedWindow.SashPos(Idx: Integer): Integer;
begin
  Result := FTk.GetInt(WCall(['sashpos', Idx]));
end;

function TPanedWindow.SashPos(Idx, NewPos: Integer): Integer;
begin
  Result := FTk.GetInt(WCall(['sashpos', Idx, NewPos]));
end;

constructor TProgressbar.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TProgressbar.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::progressbar', Pairs);
end;

procedure TProgressbar.Start;
begin
  WCall(['start']);
end;

procedure TProgressbar.Start(Interval: Integer);
begin
  WCall(['start', Interval]);
end;

procedure TProgressbar.Step;
begin
  WCall(['step']);
end;

procedure TProgressbar.Step(Amount: Double);
begin
  WCall(['step', Amount]);
end;

procedure TProgressbar.Stop;
begin
  WCall(['stop']);
end;

constructor TRadiobutton.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TRadiobutton.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::radiobutton', Pairs);
end;

function TRadiobutton.Invoke: TTkValue;
begin
  Result := WCall(['invoke']);
end;

{ ---- Scale, Scrollbar, Separator, Sizegrip, Spinbox ---- }

constructor TScale.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScale.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::scale', Pairs);
end;

function TScale.Identify(X, Y: Integer): string;
begin
  Result := DoIdentify(Self, X, Y);
end;

function TScale.Instate(const States: array of string): Boolean;
begin
  Result := DoInstate(Self, States);
end;

function TScale.Instate(const States: array of string;
  const Callback: TTkValue): Boolean;
begin
  Result := DoInstate(Self, States);
  if Result and (Callback.Kind = tvCallback) then
    (Callback.Intf as ITkCallback).Invoke(nil);
end;

function TScale.State: TStringArray;
begin
  Result := DoState(Self);
end;

function TScale.State(const States: array of string): TStringArray;
begin
  Result := DoState(Self, States);
end;

procedure TScale.Configure(const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
begin
  { the options are set by the classic widget }
  inherited Configure(Pairs);
  Cnf := TkCnfMerge(Pairs);
  { LabeledScale listens for this }
  if Cnf.HasKey('from') or Cnf.HasKey('from_') or Cnf.HasKey('to') then
    EventGenerate('<<RangeChanged>>');
end;

function TScale.Get: Double;
begin
  Result := FTk.GetDouble(WCall(['get']));
end;

function TScale.Get(X, Y: Integer): Double;
begin
  Result := FTk.GetDouble(WCall(['get', X, Y]));
end;

constructor TScrollbar.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrollbar.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::scrollbar', Pairs);
end;

function TScrollbar.Identify(X, Y: Integer): string;
begin
  Result := DoIdentify(Self, X, Y);
end;

function TScrollbar.Instate(const States: array of string): Boolean;
begin
  Result := DoInstate(Self, States);
end;

function TScrollbar.Instate(const States: array of string;
  const Callback: TTkValue): Boolean;
begin
  Result := DoInstate(Self, States);
  if Result and (Callback.Kind = tvCallback) then
    (Callback.Intf as ITkCallback).Invoke(nil);
end;

function TScrollbar.State: TStringArray;
begin
  Result := DoState(Self);
end;

function TScrollbar.State(const States: array of string): TStringArray;
begin
  Result := DoState(Self, States);
end;

constructor TSeparator.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TSeparator.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::separator', Pairs);
end;

constructor TSizegrip.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TSizegrip.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::sizegrip', Pairs);
end;

constructor TSpinbox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TSpinbox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::spinbox', Pairs);
end;

procedure TSpinbox.SetValue(const Value: TTkValue);
begin
  WCall(['set', Value]);
end;

{ ---- Treeview ---- }

constructor TTreeview.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TTreeview.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  CreateBare;
  Build(AMaster, 'ttk::treeview', Pairs);
end;

function TTreeview.Identify(X, Y: Integer): string;
begin
  Result := DoIdentify(Self, X, Y);
end;

function TTreeview.Instate(const States: array of string): Boolean;
begin
  Result := DoInstate(Self, States);
end;

function TTreeview.Instate(const States: array of string;
  const Callback: TTkValue): Boolean;
begin
  Result := DoInstate(Self, States);
  if Result and (Callback.Kind = tvCallback) then
    (Callback.Intf as ITkCallback).Invoke(nil);
end;

function TTreeview.State: TStringArray;
begin
  Result := DoState(Self);
end;

function TTreeview.State(const States: array of string): TStringArray;
begin
  Result := DoState(Self, States);
end;

function TTreeview.BBox(const ItemId: TTkValue): TIntArray;
begin
  Result := GetInts(WCall(['bbox', ItemId]));
end;

function TTreeview.BBox(const ItemId, Column: TTkValue): TIntArray;
begin
  Result := GetInts(WCall(['bbox', ItemId, Column]));
end;

function TTreeview.GetChildren(const ItemId: string): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['children', ItemId]));
end;

procedure TTreeview.SetChildren(const ItemId: string;
  const NewChildren: array of TTkValue);
begin
  { one argument with the list of the items }
  WCall(['children', ItemId, TkTuple(NewChildren)]);
end;

function TTreeview.Column(const AColumn: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := ValOrDict(FTk, Pairs, [Self, 'column', AColumn]);
end;

procedure TTreeview.Delete(const ItemIds: array of TTkValue);
begin
  WCall(['delete', TkTuple(ItemIds)]);
end;

procedure TTreeview.Detach(const ItemIds: array of TTkValue);
begin
  WCall(['detach', TkTuple(ItemIds)]);
end;

function TTreeview.Exists(const ItemId: TTkValue): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['exists', ItemId]));
end;

function TTreeview.FocusItem: string;
begin
  Result := WCall(['focus']).AsStr;
end;

procedure TTreeview.FocusItem(const ItemId: TTkValue);
begin
  WCall(['focus', ItemId]);
end;

function TTreeview.Heading(const AColumn: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
var
  Cnf: TTkValue;
begin
  if (Length(Pairs) = 1) and (Pairs[0].Kind = tvStr) then
    Exit(ValOrDict(FTk, Pairs, [Self, 'heading', AColumn]));
  Cnf := TkCnfMerge(Pairs);
  if Cnf.HasKey('command') and (Cnf['command'].Kind = tvCallback) then
    Cnf.Put('command', Master.RegisterFunc(Cnf['command'], True));
  Result := ValOrDict(FTk, [Cnf], [Self, 'heading', AColumn]);
end;

function TTreeview.IdentifyPart(const Component: string;
  X, Y: Integer): string;
begin
  Result := WCall(['identify', Component, X, Y]).AsStr;
end;

function TTreeview.IdentifyRow(Y: Integer): string;
begin
  { only the place across the wanted direction counts }
  Result := IdentifyPart('row', 0, Y);
end;

function TTreeview.IdentifyColumn(X: Integer): string;
begin
  Result := IdentifyPart('column', X, 0);
end;

function TTreeview.IdentifyRegion(X, Y: Integer): string;
begin
  Result := IdentifyPart('region', X, Y);
end;

function TTreeview.IdentifyElement(X, Y: Integer): string;
begin
  Result := IdentifyPart('element', X, Y);
end;

function TTreeview.Index(const ItemId: TTkValue): Integer;
begin
  Result := FTk.GetInt(WCall(['index', ItemId]));
end;

function TTreeview.Insert(const Parent: string; const Idx: TTkValue;
  const Pairs: array of TTkValue): string;
begin
  { Tk chooses the name of the item }
  Result := WCallCat(['insert', Parent, Idx],
    TtkFormatOptDict(TkCnfMerge(Pairs))).AsStr;
end;

function TTreeview.Insert(const Parent: string; const Idx: TTkValue;
  const Iid: string; const Pairs: array of TTkValue): string;
begin
  { the program chooses the name of the item }
  Result := WCallCat(['insert', Parent, Idx, '-id', Iid],
    TtkFormatOptDict(TkCnfMerge(Pairs))).AsStr;
end;

function TTreeview.Item(const AItem: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := ValOrDict(FTk, Pairs, [Self, 'item', AItem]);
end;

procedure TTreeview.Move(const ItemId: TTkValue; const Parent: string;
  const Idx: TTkValue);
begin
  { moving also brings back a detached item }
  WCall(['move', ItemId, Parent, Idx]);
end;

procedure TTreeview.Reattach(const ItemId: TTkValue; const Parent: string;
  const Idx: TTkValue);
begin
  Move(ItemId, Parent, Idx);
end;

function TTreeview.NextItem(const ItemId: TTkValue): string;
begin
  Result := WCall(['next', ItemId]).AsStr;
end;

function TTreeview.Parent(const ItemId: TTkValue): string;
begin
  Result := WCall(['parent', ItemId]).AsStr;
end;

function TTreeview.PrevItem(const ItemId: TTkValue): string;
begin
  Result := WCall(['prev', ItemId]).AsStr;
end;

procedure TTreeview.See(const ItemId: TTkValue);
begin
  WCall(['see', ItemId]);
end;

function TTreeview.Selection: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['selection']));
end;

{ the items, or the one tuple of them }
function ItemTuple(const ItemIds: array of TTkValue): TTkValue;
begin
  if (Length(ItemIds) = 1) and (ItemIds[0].Kind = tvTuple) then
    Result := ItemIds[0]
  else
    Result := TkTuple(ItemIds);
end;

procedure TTreeview.SelectionSet(const ItemIds: array of TTkValue);
begin
  WCall(['selection', 'set', ItemTuple(ItemIds)]);
end;

procedure TTreeview.SelectionAdd(const ItemIds: array of TTkValue);
begin
  WCall(['selection', 'add', ItemTuple(ItemIds)]);
end;

procedure TTreeview.SelectionRemove(const ItemIds: array of TTkValue);
begin
  WCall(['selection', 'remove', ItemTuple(ItemIds)]);
end;

procedure TTreeview.SelectionToggle(const ItemIds: array of TTkValue);
begin
  WCall(['selection', 'toggle', ItemTuple(ItemIds)]);
end;

function TTreeview.RowValues(const ItemId: TTkValue): TTkValue;
begin
  { the values by the names of the columns }
  Result := TclObjsToPy(TkSplitDict(FTk, WCall(['set', ItemId]), False));
end;

function TTreeview.Cell(const ItemId, AColumn: TTkValue): TTkValue;
begin
  Result := WCall(['set', ItemId, AColumn]);
end;

procedure TTreeview.SetCell(const ItemId, AColumn, Value: TTkValue);
begin
  WCall(['set', ItemId, AColumn, Value]);
end;

function TTreeview.TagBind(const TagName, Sequence: string;
  const Callback: TTkValue): string;
begin
  Result := DoBind([Self, 'tag', 'bind', TagName], Sequence, Callback,
    False).AsStr;
end;

function TTreeview.TagConfigure(const TagName: string;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := ValOrDict(FTk, Pairs, [Self, 'tag', 'configure', TagName]);
end;

function TTreeview.TagHas(const TagName: string): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['tag', 'has', TagName]));
end;

function TTreeview.TagHas(const TagName: string;
  const ItemId: TTkValue): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['tag', 'has', TagName, ItemId]));
end;

{ ---- LabeledScale ---- }

constructor TLabeledScale.Create(AMaster: TMisc; Variable: TVariable;
  const FromValue, ToValue: TTkValue; const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
  Dummy: TLabel;
begin
  Cnf := TkCnfMerge(Pairs);
  { the number stands above the scale unless told otherwise }
  FLabelTop := True;
  if Cnf.HasKey('compound') then
  begin
    FLabelTop := Cnf['compound'].AsStr = 'top';
    Cnf.Remove('compound');
  end;
  inherited Create(AMaster, [Cnf]);
  FVariable := Variable;
  if FVariable = nil then
    { its own variable, freed with the master }
    FVariable := TIntVar.Create(Master);
  FVariable.SetValue(FromValue);
  FLastValid := FromValue.AsFloat;
  FLabel := TLabel.Create(Self);
  { the scale and the program share the variable }
  FScale := TScale.Create(Self, ['variable', FVariable, 'from_', FromValue,
    'to', ToValue]);
  FScale.Bind('<<RangeChanged>>', @Adjust);
  if FLabelTop then
    FScale.Pack(['side', 'bottom', 'fill', 'x'])
  else
    FScale.Pack(['side', 'top', 'fill', 'x']);
  { the dummy is required to make the frame high enough }
  Dummy := TLabel.Create(Self);
  if FLabelTop then
    Dummy.Pack(['side', 'top'])
  else
    Dummy.Pack(['side', 'bottom']);
  Dummy.Lower;
  { the label moves along with the slider }
  if FLabelTop then
    FLabel.Place(['anchor', 'n'])
  else
    FLabel.Place(['anchor', 's']);
  { three reasons to move the label: a new value, size or window }
  FTraceCb := FVariable.TraceAdd('write', @Adjust);
  Bind('<Configure>', @Adjust);
  Bind('<Map>', @Adjust);
end;

procedure TLabeledScale.DropTrace;
begin
  { only once }
  if FTraceCb <> '' then
    FVariable.TraceRemove('write', FTraceCb);
  FTraceCb := '';
end;

procedure TLabeledScale.CloseWindow;
begin
  DropTrace;
  inherited CloseWindow;
  { later calls must not use the widgets }
  FLabel := nil;
  FScale := nil;
end;

procedure TLabeledScale.DestroyWidget;
begin
  DropTrace;
  inherited DestroyWidget;
end;

procedure TLabeledScale.AdjustLabel;
var
  XY: TIntArray;
  Y: Integer;
begin
  { the widget may have been closed meanwhile }
  if FLabel = nil then
    Exit;
  { the place of the slider must be up to date }
  UpdateIdleTasks;
  XY := FScale.Coords;
  if FLabelTop then
    Y := FScale.WinfoY - FLabel.WinfoReqHeight
  else
    Y := FScale.WinfoReqHeight + FLabel.WinfoReqHeight;
  FLabel.PlaceConfigure(['x', XY[0], 'y', Y]);
end;

{ the variable as a number; TIntVar.Get cuts the fraction off }
function TLabeledScale.GetValue: Double;
begin
  if FVariable is TIntVar then
    Result := TIntVar(FVariable).Get
  else
    Result := FTk.GetDouble(FVariable.Get);
end;

procedure TLabeledScale.PutValue(V: Double);
begin
  { the variable converts it to its own type }
  FVariable.SetValue(V);
end;

procedure TLabeledScale.Adjust;
var
  First, Last, Swap, NewVal: Double;
begin
  if FScale = nil then
    Exit;
  First := FTk.GetDouble(FScale['from']);
  Last := FTk.GetDouble(FScale['to']);
  { a scale may run the other way }
  if Last < First then
  begin
    Swap := First;
    First := Last;
    Last := Swap;
  end;
  NewVal := GetValue;
  if (NewVal < First) or (NewVal > Last) then
  begin
    { value outside range, set value back to the last valid one }
    PutValue(FLastValid);
    Exit;
  end;
  FLastValid := NewVal;
  if FVariable is TIntVar then
    FLabel['text'] := TIntVar(FVariable).Get
  else
    FLabel['text'] := NewVal;
  { later, when the scale has moved its slider }
  AfterIdle(@AdjustLabel);
end;

{ ---- OptionMenu ---- }

constructor TOptionMenu.Create(AMaster: TMisc; Variable: TVariable;
  const Default: TTkValue; const Values: array of TTkValue;
  const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
  Style, Direction: TTkValue;

  { takes an option out of Cnf }
  function Take(const Key: string): TTkValue;
  begin
    Result := TkNone;
    if Cnf.HasKey(Key) then
      Result := Cnf[Key];
    Cnf.Remove(Key);
  end;

begin
  Cnf := TkCnfMerge(Pairs);
  Style := Take('style');
  Direction := Take('direction');
  FCallback := Take('command');
  inherited Create(AMaster, ['textvariable', Variable, 'style', Style,
    'direction', Direction]);
  { the menu comes from the classic widgets }
  FMenu := Tkinter.TMenu.Create(Self, ['tearoff', False]);
  Configure(['menu', FMenu]);
  { kept for the entries of the menu }
  FVariable := Variable;
  if Cnf.Count > 0 then
    raise ETclError.Create('unknown option -' + Cnf.KeyAt(0));
  SetMenu(Default, Values);
end;

procedure TOptionMenu.Chosen(const Args: array of TTkValue);
begin
  { the program is told which value it was }
  (FCallback.Intf as ITkCallback).Invoke(TkArray(Args));
end;

procedure TOptionMenu.SetMenu(const Default: TTkValue;
  const Values: array of TTkValue);
var
  N: Integer;
begin
  { the old entries go first }
  FMenu.Delete(0, 'end');
  for N := 0 to High(Values) do
    if FCallback.Kind = tvCallback then
      FMenu.AddRadiobutton(['label', Values[N], 'command',
        TkPartial(@Chosen, [Values[N]]), 'variable', FVariable])
    else
      FMenu.AddRadiobutton(['label', Values[N], 'variable', FVariable]);
  { an empty default leaves the variable alone }
  if Default.AsBool then
    FVariable.SetValue(Default);
end;

end.
