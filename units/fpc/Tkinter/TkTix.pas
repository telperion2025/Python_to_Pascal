unit TkTix;

{ TkTix - Free Pascal port of Python's tkinter.tix: the widgets of the Tcl
  package Tix.

  Translated from CPython 3.12, Lib/tkinter/tix.py.

  Tix must be installed (on Debian and Ubuntu the package tix), which
  nobody maintains any more. Python has taken the module out after 3.12;
  for new programs the widgets of the unit TkTtk are the better choice.

    uses Tkinter, TkTix;

    Root := TkTix.TTk.Create;
    Box := TkTix.TComboBox.Create(Root, ['label', 'Month:', 'dropdown', 1,
      'options', 'entry.width 12']);
    Box.Insert('end', 'January');
    (Box.Subs['entry'] as Tkinter.TEntry).SelectionClear;

  Most widgets consist of others. Python has those as attributes
  (box.entry); here they are in Subs, by the same names, as objects of
  their classes: those of the unit Tkinter or of this unit. They belong to
  the widget, so do not free them.

  Adaptations:
  - Every widget of Tk can be put in its place by the Tix Form. Python adds
    the methods to its class Widget; here a class helper does that, with
    Form in front of their names, such as FormCheck.
  - The methods of the class tixCommand are those of TTk.
  - A name of an entry or page is a string, and an empty one stands for
    None.
  - TPanedWindow.Delete and TDisplayStyle.Config work. In Python the one
    ends with a KeyError after the pane is gone, and the other calls a
    method that is not there.
  - Python warns when the module is imported that it is deprecated. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Tkinter;

const
  TIX_WINDOW = 'window';
  TIX_TEXT = 'text';
  TIX_STATUS = 'status';
  TIX_IMMEDIATE = 'immediate';
  TIX_IMAGE = 'image';
  TIX_IMAGETEXT = 'imagetext';
  TIX_BALLOON = 'balloon';
  TIX_AUTO = 'auto';
  TIX_ACROSSTOP = 'acrosstop';
  { for TGrid }
  TIX_ASCII = 'ascii';
  TIX_CELL = 'cell';
  TIX_COLUMN = 'column';
  TIX_DECREASING = 'decreasing';
  TIX_INCREASING = 'increasing';
  TIX_INTEGER = 'integer';
  TIX_MAIN = 'main';
  TIX_MAX = 'max';
  TIX_REAL = 'real';
  TIX_ROW = 'row';
  TIX_S_REGION = 's-region';
  TIX_X_REGION = 'x-region';
  TIX_Y_REGION = 'y-region';

type
  { tkinter.tix.Tk: the first window of a program that uses Tix }
  TTk = class(Tkinter.TTk)
  public
    constructor Create;
    constructor Create(const ScreenName, BaseName: string;
      const AClassName: string = 'Tix');
    procedure DestroyWidget; override;
    { a folder that is searched for bitmaps and pictures }
    procedure TixAddBitmapDir(const Directory: string);
    function TixCGet(const Option: string): TTkValue;
    { all options, one option without its '-', or pairs that are set }
    function TixConfigure: TTkValue;
    function TixConfigure(const Option: string): TTkValue;
    procedure TixConfigure(const Pairs: array of TTkValue);
    { the path name of a dialog for files that all widgets share.
      DlgClass: tixFileSelectDialog or tixExFileSelectDialog }
    function TixFileDialog(const DlgClass: string = ''): string;
    { the names of the bitmap or picture in those folders, or '' }
    function TixGetBitmap(const AName: string): string;
    function TixGetImage(const AName: string): string;
    { a colour or font of the scheme }
    function TixOptionGet(const AName: string): string;
    { another scheme and set of fonts }
    procedure TixResetOptions(const NewScheme, NewFontSet: string;
      const NewScmPrio: string = '');
  end;

  { tkinter.tix.Form: a widget is put in its place by what its sides are
    attached to: ['top', 0, 'left', Other, 'right', '%50'] }
  TTixForm = class helper for TWidget
  public
    procedure Form(const Pairs: array of TTkValue);
    { False if the attachments form a circle }
    function FormCheck: Boolean;
    procedure FormForget;
    { the grid that % stands for, 100 x 100 if it is not set }
    function FormGrid: TIntArray;
    procedure FormGrid(XSize, YSize: Integer);
    function FormInfo: TTkValue;
    function FormInfo(const Option: string): TTkValue;
    function FormSlaves: TMiscArray;
  end;

  { tkinter.tix.TixWidget }
  TTixWidget = class(TXYViewWidget)
  private
    FSubs: TStringList;
    function GetSub(const AName: string): TMisc;
  protected
    { TixWidget.__init__: Static are options that only work at the
      creation }
    procedure BuildTix(AMaster: TMisc; const AWidgetName: string;
      const Static: array of string; const Pairs: array of TTkValue);
    { makes the objects for the parts. Attached: this widget is a part
      itself }
    procedure MakeSubs(Attached: Boolean); virtual;
    { an object for the part AName, which Subs then has as Key. Without
      CheckPath it is a child of this window. }
    function NewSub(const Key, AName: string; AClass: TBaseWidgetClass;
      OwnsWindow: Boolean = True; CheckPath: Boolean = True): TBaseWidget;
    function HasSub(const AName: string): Boolean;
    { destroys it, and takes it out of Subs }
    procedure DropSub(const AName: string);
    { the path name of a part, or '' }
    function SubwidgetName(const AName: string): string;
    function SubwidgetsOf(const Names: TTkValue): TMiscArray;
    procedure ForgetChild(Child: TMisc); override;
  public
    destructor Destroy; override;
    { True turns off that changes are drawn }
    procedure SetSilent(const Value: TTkValue);
    { asks Tix for a part by its name }
    function Subwidget(const AName: string): TMisc;
    function SubwidgetsAll: TMiscArray;
    { sets an option of all parts }
    procedure ConfigAll(const Option: string; const Value: TTkValue);
    { ImgType is compound, for a picture with a text, or a type of Tk. It
      gives the name of the image. }
    function ImageCreate(const ImgType: string;
      const Pairs: array of TTkValue): string;
    procedure ImageDelete(const ImgName: string);
    { the parts by their names }
    property Subs[const AName: string]: TMisc read GetSub;
  end;

  { tkinter.tix.TixSubWidget: a part without a class of its own, such as the
    page of a notebook }
  TTixSubWidget = class(TTixWidget)
  end;

  { tkinter.tix.DisplayStyle: how items of a THList, TTList or TGrid look.
    It belongs to its master, or to the widget refwindow. }
  TDisplayStyle = class(TTkObject)
  private
    FTk: TTkApp;
    FStyleName: string;
    function GetItem(const Key: string): TTkValue;
    procedure SetItem(const Key: string; const Value: TTkValue);
    function Line(const Words, Pairs: array of TTkValue): TTkValueArray;
  public
    { ItemType: text, image, imagetext or window }
    constructor Create(const ItemType: string;
      const Pairs: array of TTkValue; AMaster: TMisc = nil);
    function TclName: string; override;
    procedure Delete;
    { all options, or sets them }
    function Config: TTkValue;
    procedure Config(const Pairs: array of TTkValue);
    property Items[const Key: string]: TTkValue read GetItem
      write SetItem; default;
  end;

  { tkinter.tix.HList: a list of entries with names such as a.b }
  THList = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Add(const Entry: string): string;
    function Add(const Entry: string;
      const Pairs: array of TTkValue): string;
    { a new entry with a name of its own; Parent '' is the top }
    function AddChild(const Parent: string;
      const Pairs: array of TTkValue): string;
    procedure AnchorSet(const Entry: string);
    procedure AnchorClear;
    function ColumnWidth(Col: Integer): Integer;
    { Width: pixels, or an empty text for the width of the contents }
    procedure ColumnWidth(Col: Integer; const Width: TTkValue);
    procedure ColumnWidthChars(Col, Chars: Integer);
    procedure DeleteAll;
    procedure DeleteEntry(const Entry: string);
    procedure DeleteOffsprings(const Entry: string);
    procedure DeleteSiblings(const Entry: string);
    procedure DragSiteSet(const Entry: string);
    procedure DragSiteClear;
    procedure DropSiteSet(const Entry: string);
    procedure DropSiteClear;
    procedure HeaderCreate(Col: Integer; const Pairs: array of TTkValue);
    function HeaderConfigure(Col: Integer): TTkValue;
    procedure HeaderConfigure(Col: Integer; const Pairs: array of TTkValue);
    { here and below Option has its '-', as in Python }
    function HeaderCGet(Col: Integer; const Option: string): TTkValue;
    function HeaderExists(Col: Integer): Boolean;
    function HeaderExist(Col: Integer): Boolean;
    procedure HeaderDelete(Col: Integer);
    function HeaderSize(Col: Integer): TIntArray;
    procedure HideEntry(const Entry: string);
    procedure IndicatorCreate(const Entry: string;
      const Pairs: array of TTkValue);
    function IndicatorConfigure(const Entry: string): TTkValue;
    procedure IndicatorConfigure(const Entry: string;
      const Pairs: array of TTkValue);
    function IndicatorCGet(const Entry: string;
      const Option: string): TTkValue;
    function IndicatorExists(const Entry: string): Boolean;
    procedure IndicatorDelete(const Entry: string);
    function IndicatorSize(const Entry: string): TIntArray;
    function InfoAnchor: string;
    { empty if the entry cannot be seen }
    function InfoBBox(const Entry: string): TIntArray;
    function InfoChildren: TStringArray;
    function InfoChildren(const Entry: string): TStringArray;
    function InfoData(const Entry: string): TTkValue;
    function InfoDragSite: string;
    function InfoDropSite: string;
    function InfoExists(const Entry: string): Boolean;
    function InfoHidden(const Entry: string): Boolean;
    function InfoNext(const Entry: string): string;
    function InfoParent(const Entry: string): string;
    function InfoPrev(const Entry: string): string;
    function InfoSelection: TStringArray;
    function ItemCGet(const Entry: string; Col: Integer;
      const Option: string): TTkValue;
    function ItemConfigure(const Entry: string; Col: Integer): TTkValue;
    procedure ItemConfigure(const Entry: string; Col: Integer;
      const Pairs: array of TTkValue);
    procedure ItemCreate(const Entry: string; Col: Integer;
      const Pairs: array of TTkValue);
    function ItemExists(const Entry: string; Col: Integer): Boolean;
    procedure ItemDelete(const Entry: string; Col: Integer);
    function EntryCGet(const Entry: string; const Option: string): TTkValue;
    function EntryConfigure(const Entry: string): TTkValue;
    procedure EntryConfigure(const Entry: string;
      const Pairs: array of TTkValue);
    function Nearest(Y: Integer): string;
    procedure See(const Entry: string);
    procedure SelectionClear; override;
    { of the entries from First to Last }
    procedure SelectionClear(const First: string;
      const Last: string = ''); overload;
    function SelectionIncludes(const Entry: string): Boolean;
    procedure SelectionSet(const First: string);
    procedure SelectionSet(const First: string; const Last: string);
    procedure ShowEntry(const Entry: string);
  end;

  { tkinter.tix.TList: a list in columns or rows }
  TTList = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure ActiveSet(const Idx: TTkValue);
    procedure ActiveClear;
    procedure AnchorSet(const Idx: TTkValue);
    procedure AnchorClear;
    procedure Delete(const First: TTkValue);
    procedure Delete(const First: TTkValue; const Last: TTkValue);
    procedure DragSiteSet(const Idx: TTkValue);
    procedure DragSiteClear;
    procedure DropSiteSet(const Idx: TTkValue);
    procedure DropSiteClear;
    procedure Insert(const Idx: TTkValue; const Pairs: array of TTkValue);
    { -1 for none }
    function InfoActive: Integer;
    function InfoAnchor: Integer;
    function InfoDown(const Idx: TTkValue): Integer;
    function InfoLeft(const Idx: TTkValue): Integer;
    function InfoRight(const Idx: TTkValue): Integer;
    function InfoSelection: TIntArray;
    function InfoSize: Integer;
    function InfoUp(const Idx: TTkValue): Integer;
    function Nearest(X: Integer; Y: Integer): Integer;
    procedure See(const Idx: TTkValue);
    procedure SelectionClear; override;
    function SelectionIncludes(const Idx: TTkValue): Boolean;
    procedure SelectionSet(const First: TTkValue);
    procedure SelectionSet(const First: TTkValue; const Last: TTkValue);
  end;

  { tkinter.tix.ScrolledListBox }
  TScrolledListBox = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.ScrolledHList }
  TScrolledHList = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.ScrolledText }
  TScrolledText = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.ScrolledTList }
  TScrolledTList = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.ScrolledWindow }
  TScrolledWindow = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.Balloon: help that pops up over a widget }
  TBalloon = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    { Pairs: balloonmsg, statusmsg or msg }
    procedure BindWidget(Widget: TMisc; const Pairs: array of TTkValue);
    procedure UnbindWidget(Widget: TMisc);
  end;

  { tkinter.tix.ButtonBox }
  TButtonBox = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    { the path name of the new button, which Subs[AName] has as well }
    function Add(const AName: string;
      const Pairs: array of TTkValue): string;
    procedure Invoke(const AName: string);
  end;

  { tkinter.tix.ComboBox: an entry with a list }
  TComboBox = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure AddHistory(const S: string);
    procedure AppendHistory(const S: string);
    procedure Insert(const Idx: TTkValue; const S: string);
    procedure Pick(const Idx: TTkValue);
  end;

  { tkinter.tix.Control: an entry for a number, with two arrows }
  TControl = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Decrement;
    procedure Increment;
    procedure Invoke;
    procedure Update;
  end;

  { tkinter.tix.DirList }
  TDirList = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure ChDir(const Dir: string);
  end;

  { tkinter.tix.DirTree }
  TDirTree = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure ChDir(const Dir: string);
  end;

  { the part of a TDirSelectBox }
  TFileComboBox = class(TComboBox)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  end;

  { tkinter.tix.DirSelectBox }
  TDirSelectBox = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.ExFileSelectBox }
  TExFileSelectBox = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Filter;
    procedure Invoke;
  end;

  { tkinter.tix.DirSelectDialog }
  TDirSelectDialog = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure PopUp;
    procedure PopDown;
  end;

  { tkinter.tix.ExFileSelectDialog }
  TExFileSelectDialog = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure PopUp;
    procedure PopDown;
  end;

  { tkinter.tix.FileSelectBox }
  TFileSelectBox = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    { filter; the name is that of a subwidget }
    procedure ApplyFilter;
    procedure Invoke;
  end;

  { tkinter.tix.StdButtonBox }
  TStdButtonBox = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Invoke(const AName: string);
  end;

  { tkinter.tix.FileSelectDialog }
  TFileSelectDialog = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure PopUp;
    procedure PopDown;
  end;

  { tkinter.tix.FileEntry }
  TFileEntry = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure Invoke;
  end;

  { tkinter.tix.InputOnly: an invisible window that gets events }
  TInputOnly = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.LabelEntry }
  TLabelEntry = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.LabelFrame }
  TLabelFrame = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.Meter }
  TMeter = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.PanedWindow }
  TPanedWindow = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Add(const AName: string;
      const Pairs: array of TTkValue): TTixSubWidget;
    procedure Delete(const AName: string);
    procedure Forget(const AName: string);
    function PaneCGet(const AName: string; const Option: string): TTkValue;
    function PaneConfigure(const AName: string): TTkValue;
    procedure PaneConfigure(const AName: string;
      const Pairs: array of TTkValue);
    function Panes: TMiscArray;
  end;

  { tkinter.tix.ListNoteBook }
  TListNoteBook = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Add(const AName: string;
      const Pairs: array of TTkValue): TTixSubWidget;
    function Page(const AName: string): TMisc;
    function Pages: TMiscArray;
    procedure RaisePage(const AName: string);
  end;

  { tkinter.tix.NoteBook }
  TNoteBook = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Add(const AName: string;
      const Pairs: array of TTkValue): TTixSubWidget;
    procedure Delete(const AName: string);
    function Page(const AName: string): TMisc;
    function Pages: TMiscArray;
    procedure RaisePage(const AName: string);
    function Raised: string;
  end;

  { tkinter.tix.NoteBookFrame }
  TNoteBookFrame = class(TTixWidget)
  end;

  { tkinter.tix.OptionMenu }
  TOptionMenu = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure AddCommand(const AName: string;
      const Pairs: array of TTkValue);
    procedure AddSeparator(const AName: string;
      const Pairs: array of TTkValue);
    procedure Delete(const AName: string);
    procedure Disable(const AName: string);
    procedure Enable(const AName: string);
  end;

  { tkinter.tix.PopupMenu }
  TPopupMenu = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure BindWidget(Widget: TMisc);
    procedure UnbindWidget(Widget: TMisc);
    procedure PostWidget(Widget: TMisc; X, Y: Integer);
  end;

  { tkinter.tix.ResizeHandle }
  TResizeHandle = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure AttachWidget(Widget: TMisc);
    procedure DetachWidget(Widget: TMisc);
    procedure Hide(Widget: TMisc);
    procedure Show(Widget: TMisc);
  end;

  { tkinter.tix.Select: buttons that can be chosen }
  TSelect = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    function Add(const AName: string;
      const Pairs: array of TTkValue): Tkinter.TButton;
    procedure Invoke(const AName: string);
  end;

  { tkinter.tix.Shell }
  TShell = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

  { tkinter.tix.DialogShell }
  TDialogShell = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure PopDown;
    procedure PopUp;
    procedure Center;
  end;

  { tkinter.tix.Tree }
  TTree = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    { the modes of all entries: none, open or close }
    procedure AutoSetMode;
    procedure Close(const EntryPath: string);
    function GetMode(const EntryPath: string): string;
    procedure Open(const EntryPath: string);
    { Mode: 'open' if the entry has hidden children, 'close' if they are
      shown, 'none' }
    procedure SetMode(const EntryPath: string;
      const Mode: string = 'none');
  end;

  { tkinter.tix.CheckList }
  TCheckList = class(TTixWidget)
  protected
    procedure MakeSubs(Attached: Boolean); override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    { the modes of all entries: none, open or close }
    procedure AutoSetMode;
    procedure Close(const EntryPath: string);
    function GetMode(const EntryPath: string): string;
    procedure Open(const EntryPath: string);
    { the entries with the status on, off or default }
    function GetSelection(const Mode: string = 'on'): TStringArray;
    function GetStatus(const EntryPath: string): string;
    procedure SetStatus(const EntryPath: string;
      const Mode: string = 'on');
  end;

  { tkinter.tix.CObjView }
  TCObjView = class(TTixWidget)
  end;

  { tkinter.tix.Grid: a table of display items }
  TGrid = class(TTixWidget)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure AnchorClear;
    function AnchorGet: TIntArray;
    procedure AnchorSet(X: Integer; Y: Integer);
    procedure DeleteRow(const First: TTkValue);
    procedure DeleteRow(const First: TTkValue; const Last: TTkValue);
    procedure DeleteColumn(const First: TTkValue);
    procedure DeleteColumn(const First: TTkValue; const Last: TTkValue);
    procedure EditApply;
    procedure EditSet(X: Integer; Y: Integer);
    { here a '-' in front of Option is not needed }
    function EntryCGet(X, Y: Integer; const Option: string): TTkValue;
    { [] : all values; with one name: that one; pairs: sets }
    function EntryConfigure(X, Y: Integer;
      const Pairs: array of TTkValue): TTkValue;
    function InfoExists(X: Integer; Y: Integer): Boolean;
    function InfoBBox(X: Integer; Y: Integer): TIntArray;
    procedure MoveColumn(First: Integer; Last: Integer; Offset: Integer);
    procedure MoveRow(First: Integer; Last: Integer; Offset: Integer);
    function Nearest(X: Integer; Y: Integer): TIntArray;
    { set: a display item for a cell. ItemType '' is the default one. }
    procedure SetValue(X, Y: Integer; const ItemType: string;
      const Pairs: array of TTkValue);
    { without pairs the sizes that are set }
    function SizeColumn(const Idx: TTkValue;
      const Pairs: array of TTkValue): TStringArray;
    function SizeRow(const Idx: TTkValue;
      const Pairs: array of TTkValue): TStringArray;
    procedure Unset(X: Integer; Y: Integer);
  end;

  { tkinter.tix.ScrolledGrid }
  TScrolledGrid = class(TGrid)
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
  end;

{ the name of a widget for the option database }
function OptionName(Widget: TMisc): string;
{ the value of the option filetypes, from a dict of patterns and names }
function FileTypeList(const Types: TTkValue): string;

implementation

{ ---- Tk ---- }

constructor TTk.Create;
begin
  Create('', '');
end;

constructor TTk.Create(const ScreenName, BaseName, AClassName: string);
var
  TixLib: string;
begin
  inherited Create(ScreenName, BaseName, AClassName);
  TixLib := GetEnvironmentVariable('TIX_LIBRARY');
  { Tix may lie next to the program, or in the folder of the variable }
  Tk.Eval('global auto_path; lappend auto_path [file dir [info nameof]]');
  if TixLib <> '' then
  begin
    Tk.Eval('global auto_path; lappend auto_path {' + TixLib + '}');
    Tk.Eval('global tcl_pkgPath; lappend tcl_pkgPath {' + TixLib + '}');
  end;
  Tk.Eval('package require Tix');
end;

procedure TTk.DestroyWidget;
begin
  { so that it is not called again }
  Protocol('WM_DELETE_WINDOW', '');
  inherited DestroyWidget;
end;

procedure TTk.TixAddBitmapDir(const Directory: string);
begin
  Tk.Call(['tix', 'addbitmapdir', Directory]);
end;

function TTk.TixCGet(const Option: string): TTkValue;
begin
  Result := Tk.Call(['tix', 'cget', Option]);
end;

function TTk.TixConfigure: TTkValue;
begin
  Result := GetConfigure(['tix', 'configure']);
end;

function TTk.TixConfigure(const Option: string): TTkValue;
begin
  Result := GetConfigure1(['tix', 'configure'], Option);
end;

procedure TTk.TixConfigure(const Pairs: array of TTkValue);
begin
  Tk.CallArray(TkConcat(['tix', 'configure'], Options(Pairs)));
end;

function TTk.TixFileDialog(const DlgClass: string): string;
begin
  if DlgClass <> '' then
    Result := Tk.Call(['tix', 'filedialog', DlgClass]).AsStr
  else
    Result := Tk.Call(['tix', 'filedialog']).AsStr;
end;

function TTk.TixGetBitmap(const AName: string): string;
begin
  Result := Tk.Call(['tix', 'getbitmap', AName]).AsStr;
end;

function TTk.TixGetImage(const AName: string): string;
begin
  Result := Tk.Call(['tix', 'getimage', AName]).AsStr;
end;

function TTk.TixOptionGet(const AName: string): string;
begin
  Result := Tk.Call(['tix', 'option', 'get', AName]).AsStr;
end;

procedure TTk.TixResetOptions(const NewScheme, NewFontSet,
  NewScmPrio: string);
begin
  if NewScmPrio <> '' then
    Tk.Call(['tix', 'resetoptions', NewScheme, NewFontSet, NewScmPrio])
  else
    Tk.Call(['tix', 'resetoptions', NewScheme, NewFontSet]);
end;

{ ---- Form ---- }

procedure TTixForm.Form(const Pairs: array of TTkValue);
begin
  Tk.CallArray(TkConcat(['tixForm', TclName], Options(Pairs)));
end;

function TTixForm.FormCheck: Boolean;
begin
  { Tix gives 1 if there is a circle }
  Result := not Tk.GetBoolean(Tk.Call(['tixForm', 'check', TclName]));
end;

procedure TTixForm.FormForget;
begin
  Tk.Call(['tixForm', 'forget', TclName]);
end;

function TTixForm.FormGrid: TIntArray;
begin
  Result := GetInts(Tk.Call(['tixForm', 'grid', TclName]));
end;

procedure TTixForm.FormGrid(XSize, YSize: Integer);
begin
  Tk.Call(['tixForm', 'grid', TclName, XSize, YSize]);
end;

function TTixForm.FormInfo: TTkValue;
begin
  Result := Tk.Call(['tixForm', 'info', TclName]);
end;

function TTixForm.FormInfo(const Option: string): TTkValue;
begin
  if Copy(Option, 1, 1) = '-' then
    Result := Tk.Call(['tixForm', 'info', TclName, Option])
  else
    Result := Tk.Call(['tixForm', 'info', TclName, '-' + Option]);
end;

function TTixForm.FormSlaves: TMiscArray;
begin
  Result := WindowList(Tk.Call(['tixForm', 'slaves', TclName]));
end;

{ ---- TixWidget ---- }

destructor TTixWidget.Destroy;
begin
  inherited Destroy;
  FreeAndNil(FSubs);
end;

procedure TTixWidget.BuildTix(AMaster: TMisc; const AWidgetName: string;
  const Static: array of string; const Pairs: array of TTkValue);
var
  Cnf, NameOnly: TTkValue;
  Extra: TTkValueArray;
  Key: string;
  N: Integer;

  function IsStatic: Boolean;
  var
    S: string;
  begin
    for S in Static do
      if S = Key then
        Exit(True);
    { each widget has this one, for the options of its parts }
    Result := Key = 'options';
  end;

begin
  CreateBare;
  Cnf := TkCnfMerge(Pairs);
  Extra := nil;
  for N := Cnf.Count - 1 downto 0 do
  begin
    Key := Cnf.KeyAt(N);
    if not IsStatic then
      Continue;
    { in their order, and no options of the widget any more }
    Extra := TkConcat(['-' + Key, Cnf.ValueAt(N)], Extra);
    Cnf.Remove(Key);
  end;
  NameOnly := TkDict([]);
  if Cnf.HasKey('name') then
  begin
    NameOnly.Put('name', Cnf['name']);
    Cnf.Remove('name');
  end;
  BuildExtra(AMaster, AWidgetName, NameOnly, Extra);
  { the other options are set when the widget is there }
  if Cnf.Count > 0 then
    Configure([Cnf]);
  MakeSubs(False);
end;

procedure TTixWidget.MakeSubs(Attached: Boolean);
begin
  { a widget without parts }
  if Attached then
    Exit;
end;

{ TixSubWidget.__init__ }
function TTixWidget.NewSub(const Key, AName: string;
  AClass: TBaseWidgetClass; OwnsWindow, CheckPath: Boolean): TBaseWidget;
var
  Parent: TMisc;
  Path, Last, Part: string;
  N: Integer;
begin
  Parent := Self;
  Last := AName;
  Path := '';
  if CheckPath then
    { behind the name of this widget and a dot }
    Path := Copy(SubwidgetName(AName), Length(TclName) + 2, MaxInt);
  if Path <> '' then
  begin
    { the windows between this one and the part get objects, too }
    for N := 1 to Length(Path) do
      if Path[N] = '.' then
      begin
        Last := Copy(Path, 1, N - 1);
        try
          Parent := NameToWidget(Last);
        except
          on EPyKeyError do
          begin
            Part := Copy(Last, LastDelimiter('.', Last) + 1, MaxInt);
            Parent := TTixSubWidget.CreateAttached(Parent, Part, False);
          end;
        end;
      end;
    Last := Copy(Path, LastDelimiter('.', Path) + 1, MaxInt);
  end;
  Result := AClass.CreateAttached(Parent, Last, OwnsWindow);
  if Result is TTixWidget then
    TTixWidget(Result).MakeSubs(True);
  if FSubs = nil then
  begin
    FSubs := TStringList.Create;
    FSubs.CaseSensitive := True;
  end;
  N := FSubs.IndexOf(Key);
  if N >= 0 then
    FSubs.Objects[N] := Result
  else
    FSubs.AddObject(Key, Result);
end;

function TTixWidget.HasSub(const AName: string): Boolean;
begin
  Result := (FSubs <> nil) and (FSubs.IndexOf(AName) >= 0);
end;

function TTixWidget.GetSub(const AName: string): TMisc;
begin
  if not HasSub(AName) then
    raise EPyAttributeError.Create(AName);
  Result := TMisc(FSubs.Objects[FSubs.IndexOf(AName)]);
end;

procedure TTixWidget.DropSub(const AName: string);
begin
  if not HasSub(AName) then
    raise EPyKeyError.Create('''' + AName + '''');
  GetSub(AName).DestroyWidget;
  { it may have gone with its window }
  if HasSub(AName) then
    FSubs.Delete(FSubs.IndexOf(AName));
end;

procedure TTixWidget.ForgetChild(Child: TMisc);
begin
  inherited ForgetChild(Child);
  if (Child is TBaseWidget) and HasSub(TBaseWidget(Child).Name) then
    FSubs.Delete(FSubs.IndexOf(TBaseWidget(Child).Name));
end;

function TTixWidget.SubwidgetName(const AName: string): string;
begin
  try
    Result := WCall(['subwidget', AName]).AsStr;
  except
    on ETclError do
      Result := '';
  end;
end;

function TTixWidget.SubwidgetsOf(const Names: TTkValue): TMiscArray;
var
  List: TStringArray;
  N: Integer;
begin
  List := FTk.SplitStrings(Names);
  Result := nil;
  SetLength(Result, Length(List));
  for N := 0 to High(List) do
    Result[N] := Subwidget(List[N]);
end;

procedure TTixWidget.SetSilent(const Value: TTkValue);
begin
  FTk.Call(['tixSetSilent', FW, Value]);
end;

function TTixWidget.Subwidget(const AName: string): TMisc;
var
  Path: string;
begin
  Path := SubwidgetName(AName);
  if Path = '' then
    raise ETclError.Create('Subwidget ' + AName + ' not child of ' + Name);
  Result := NameToWidget(Copy(Path, Length(FW) + 2, MaxInt));
end;

function TTixWidget.SubwidgetsAll: TMiscArray;
var
  Path: string;
  Names: TStringArray;
begin
  Result := nil;
  try
    Names := FTk.SplitStrings(WCall(['subwidgets', '-all']));
  except
    on ETclError do
      Exit;
  end;
  for Path in Names do
    try
      Insert(NameToWidget(Copy(Path, Length(FW) + 2, MaxInt)), Result,
        Length(Result));
    except
      { Tix has parts that Python does not know }
      on EPyKeyError do
        ;
    end;
end;

procedure TTixWidget.ConfigAll(const Option: string; const Value: TTkValue);
var
  Path, Text: string;
begin
  if Option = '' then
    Exit;
  { as Python, this sends the repr of what is no text }
  Text := Value.Repr;
  if Value.Kind = tvStr then
    Text := Value.S;
  for Path in FTk.SplitStrings(WCall(['subwidgets', '-all'])) do
    FTk.Call([Path, 'configure', '-' + Option, Text]);
end;

function TTixWidget.ImageCreate(const ImgType: string;
  const Pairs: array of TTkValue): string;
begin
  Result := FTk.CallArray(TkConcat(['image', 'create', ImgType],
    Options(Pairs))).AsStr;
end;

procedure TTixWidget.ImageDelete(const ImgName: string);
begin
  try
    FTk.Call(['image', 'delete', ImgName]);
  except
    { it is gone already, for example with the root }
    on ETclError do
      ;
  end;
end;

{ for InfoActive and InfoAnchor of TTList, where Tix gives an empty text }
function IndexOr(const V: TTkValue): Integer;
begin
  Result := -1;
  if V.AsStr <> '' then
    Result := V.AsInt;
end;

{ ---- DisplayStyle ---- }

constructor TDisplayStyle.Create(const ItemType: string;
  const Pairs: array of TTkValue; AMaster: TMisc);
var
  Cnf: TTkValue;
begin
  inherited Create;
  Cnf := TkCnfMerge(Pairs);
  if (AMaster = nil) and Cnf.HasKey('refwindow') then
    AMaster := Cnf['refwindow'].O as TMisc;
  if AMaster = nil then
    AMaster := GetDefaultRoot('create display style');
  SetOwner(AMaster);
  FTk := AMaster.Tk;
  FStyleName := FTk.CallArray(Line(['tixDisplayStyle', ItemType],
    [Cnf])).AsStr;
end;

{ Words, and the pairs as options }
function TDisplayStyle.Line(const Words, Pairs: array of TTkValue):
  TTkValueArray;
var
  Cnf: TTkValue;
  N: Integer;
begin
  Cnf := TkCnfMerge(Pairs);
  Result := TkArray(Words);
  for N := 0 to Cnf.Count - 1 do
    Result := TkConcat(Result, ['-' + Cnf.KeyAt(N), Cnf.ValueAt(N)]);
end;

function TDisplayStyle.TclName: string;
begin
  Result := FStyleName;
end;

procedure TDisplayStyle.Delete;
begin
  FTk.Call([FStyleName, 'delete']);
end;

function TDisplayStyle.Config: TTkValue;
var
  List: TTkValue;
  Key: string;
  N: Integer;
begin
  Result := TkDict([]);
  List := FTk.SplitList(FTk.Call([FStyleName, 'configure']));
  for N := 0 to List.Count - 1 do
  begin
    { each item is the option, its names in the database and its values }
    List.Items[N] := FTk.SplitList(List.Items[N]);
    Key := Copy(List.Items[N].Items[0].AsStr, 2, MaxInt);
    List.Items[N].Items[0] := Key;
    Result.Put(Key, List.Items[N]);
  end;
end;

procedure TDisplayStyle.Config(const Pairs: array of TTkValue);
begin
  FTk.CallArray(Line([FStyleName, 'configure'], Pairs));
end;

function TDisplayStyle.GetItem(const Key: string): TTkValue;
begin
  Result := FTk.Call([FStyleName, 'cget', '-' + Key]);
end;

procedure TDisplayStyle.SetItem(const Key: string; const Value: TTkValue);
begin
  FTk.Call([FStyleName, 'configure', '-' + Key, Value]);
end;

{ ---- HList ---- }

constructor THList.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor THList.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixHList', ['columns'], Pairs);
end;

function THList.Add(const Entry: string): string;
begin
  Result := WCall(['add', Entry]).AsStr;
end;

function THList.Add(const Entry: string;
  const Pairs: array of TTkValue): string;
begin
  Result := WCallCat(['add', Entry], Options(Pairs)).AsStr;
end;

function THList.AddChild(const Parent: string;
  const Pairs: array of TTkValue): string;
begin
  Result := WCallCat(['addchild', Parent], Options(Pairs)).AsStr;
end;

procedure THList.AnchorSet(const Entry: string);
begin
  WCall(['anchor', 'set', Entry]);
end;

procedure THList.AnchorClear;
begin
  WCall(['anchor', 'clear']);
end;

function THList.ColumnWidth(Col: Integer): Integer;
begin
  Result := WCall(['column', 'width', Col]).AsInt;
end;

procedure THList.ColumnWidth(Col: Integer; const Width: TTkValue);
begin
  WCall(['column', 'width', Col, Width]);
end;

procedure THList.ColumnWidthChars(Col, Chars: Integer);
begin
  WCall(['column', 'width', Col, '-char', Chars]);
end;

procedure THList.DeleteAll;
begin
  WCall(['delete', 'all']);
end;

procedure THList.DeleteEntry(const Entry: string);
begin
  WCall(['delete', 'entry', Entry]);
end;

procedure THList.DeleteOffsprings(const Entry: string);
begin
  WCall(['delete', 'offsprings', Entry]);
end;

procedure THList.DeleteSiblings(const Entry: string);
begin
  WCall(['delete', 'siblings', Entry]);
end;

procedure THList.DragSiteSet(const Entry: string);
begin
  WCall(['dragsite', 'set', Entry]);
end;

procedure THList.DragSiteClear;
begin
  WCall(['dragsite', 'clear']);
end;

procedure THList.DropSiteSet(const Entry: string);
begin
  WCall(['dropsite', 'set', Entry]);
end;

procedure THList.DropSiteClear;
begin
  WCall(['dropsite', 'clear']);
end;

procedure THList.HeaderCreate(Col: Integer; const Pairs: array of TTkValue);
begin
  WCallCat(['header', 'create', Col], Options(Pairs));
end;

function THList.HeaderConfigure(Col: Integer): TTkValue;
begin
  Result := GetConfigure([FW, 'header', 'configure', Col]);
end;

procedure THList.HeaderConfigure(Col: Integer;
  const Pairs: array of TTkValue);
begin
  WCallCat(['header', 'configure', Col], Options(Pairs));
end;

function THList.HeaderCGet(Col: Integer; const Option: string): TTkValue;
begin
  Result := WCall(['header', 'cget', Col, Option]);
end;

function THList.HeaderExists(Col: Integer): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['header', 'exist', Col]));
end;

function THList.HeaderExist(Col: Integer): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['header', 'exist', Col]));
end;

procedure THList.HeaderDelete(Col: Integer);
begin
  WCall(['header', 'delete', Col]);
end;

function THList.HeaderSize(Col: Integer): TIntArray;
begin
  Result := GetInts(WCall(['header', 'size', Col]));
end;

procedure THList.HideEntry(const Entry: string);
begin
  WCall(['hide', 'entry', Entry]);
end;

procedure THList.IndicatorCreate(const Entry: string;
  const Pairs: array of TTkValue);
begin
  WCallCat(['indicator', 'create', Entry], Options(Pairs));
end;

function THList.IndicatorConfigure(const Entry: string): TTkValue;
begin
  Result := GetConfigure([FW, 'indicator', 'configure', Entry]);
end;

procedure THList.IndicatorConfigure(const Entry: string;
  const Pairs: array of TTkValue);
begin
  WCallCat(['indicator', 'configure', Entry], Options(Pairs));
end;

function THList.IndicatorCGet(const Entry: string;
  const Option: string): TTkValue;
begin
  Result := WCall(['indicator', 'cget', Entry, Option]);
end;

function THList.IndicatorExists(const Entry: string): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['indicator', 'exists', Entry]));
end;

procedure THList.IndicatorDelete(const Entry: string);
begin
  WCall(['indicator', 'delete', Entry]);
end;

function THList.IndicatorSize(const Entry: string): TIntArray;
begin
  Result := GetInts(WCall(['indicator', 'size', Entry]));
end;

function THList.InfoAnchor: string;
begin
  Result := WCall(['info', 'anchor']).AsStr;
end;

function THList.InfoBBox(const Entry: string): TIntArray;
begin
  Result := GetInts(WCall(['info', 'bbox', Entry]));
end;

function THList.InfoChildren: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['info', 'children']));
end;

function THList.InfoChildren(const Entry: string): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['info', 'children', Entry]));
end;

function THList.InfoData(const Entry: string): TTkValue;
begin
  Result := WCall(['info', 'data', Entry]);
end;

function THList.InfoDragSite: string;
begin
  Result := WCall(['info', 'dragsite']).AsStr;
end;

function THList.InfoDropSite: string;
begin
  Result := WCall(['info', 'dropsite']).AsStr;
end;

function THList.InfoExists(const Entry: string): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['info', 'exists', Entry]));
end;

function THList.InfoHidden(const Entry: string): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['info', 'hidden', Entry]));
end;

function THList.InfoNext(const Entry: string): string;
begin
  Result := WCall(['info', 'next', Entry]).AsStr;
end;

function THList.InfoParent(const Entry: string): string;
begin
  Result := WCall(['info', 'parent', Entry]).AsStr;
end;

function THList.InfoPrev(const Entry: string): string;
begin
  Result := WCall(['info', 'prev', Entry]).AsStr;
end;

function THList.InfoSelection: TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['info', 'selection']));
end;

function THList.ItemCGet(const Entry: string; Col: Integer;
  const Option: string): TTkValue;
begin
  Result := WCall(['item', 'cget', Entry, Col, Option]);
end;

function THList.ItemConfigure(const Entry: string; Col: Integer): TTkValue;
begin
  Result := GetConfigure([FW, 'item', 'configure', Entry, Col]);
end;

procedure THList.ItemConfigure(const Entry: string; Col: Integer;
  const Pairs: array of TTkValue);
begin
  WCallCat(['item', 'configure', Entry, Col], Options(Pairs));
end;

procedure THList.ItemCreate(const Entry: string; Col: Integer;
  const Pairs: array of TTkValue);
begin
  WCallCat(['item', 'create', Entry, Col], Options(Pairs));
end;

function THList.ItemExists(const Entry: string; Col: Integer): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['item', 'exists', Entry, Col]));
end;

procedure THList.ItemDelete(const Entry: string; Col: Integer);
begin
  WCall(['item', 'delete', Entry, Col]);
end;

function THList.EntryCGet(const Entry: string;
  const Option: string): TTkValue;
begin
  Result := WCall(['entrycget', Entry, Option]);
end;

function THList.EntryConfigure(const Entry: string): TTkValue;
begin
  Result := GetConfigure([FW, 'entryconfigure', Entry]);
end;

procedure THList.EntryConfigure(const Entry: string;
  const Pairs: array of TTkValue);
begin
  WCallCat(['entryconfigure', Entry], Options(Pairs));
end;

function THList.Nearest(Y: Integer): string;
begin
  Result := WCall(['nearest', Y]).AsStr;
end;

procedure THList.See(const Entry: string);
begin
  WCall(['see', Entry]);
end;

procedure THList.SelectionClear;
begin
  WCall(['selection', 'clear']);
end;

procedure THList.SelectionClear(const First: string; const Last: string);
begin
  if Last = '' then
    WCall(['selection', 'clear', First])
  else
    WCall(['selection', 'clear', First, Last]);
end;

function THList.SelectionIncludes(const Entry: string): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['selection', 'includes', Entry]));
end;

procedure THList.SelectionSet(const First: string);
begin
  WCall(['selection', 'set', First]);
end;

procedure THList.SelectionSet(const First: string; const Last: string);
begin
  WCall(['selection', 'set', First, Last]);
end;

procedure THList.ShowEntry(const Entry: string);
begin
  WCall(['show', 'entry', Entry]);
end;

{ ---- TList ---- }

constructor TTList.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TTList.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixTList', [], Pairs);
end;

procedure TTList.ActiveSet(const Idx: TTkValue);
begin
  WCall(['active', 'set', Idx]);
end;

procedure TTList.ActiveClear;
begin
  WCall(['active', 'clear']);
end;

procedure TTList.AnchorSet(const Idx: TTkValue);
begin
  WCall(['anchor', 'set', Idx]);
end;

procedure TTList.AnchorClear;
begin
  WCall(['anchor', 'clear']);
end;

procedure TTList.Delete(const First: TTkValue);
begin
  WCall(['delete', First]);
end;

procedure TTList.Delete(const First: TTkValue; const Last: TTkValue);
begin
  WCall(['delete', First, Last]);
end;

procedure TTList.DragSiteSet(const Idx: TTkValue);
begin
  WCall(['dragsite', 'set', Idx]);
end;

procedure TTList.DragSiteClear;
begin
  WCall(['dragsite', 'clear']);
end;

procedure TTList.DropSiteSet(const Idx: TTkValue);
begin
  WCall(['dropsite', 'set', Idx]);
end;

procedure TTList.DropSiteClear;
begin
  WCall(['dropsite', 'clear']);
end;

procedure TTList.Insert(const Idx: TTkValue; const Pairs: array of TTkValue);
begin
  WCallCat(['insert', Idx], Options(Pairs));
end;

function TTList.InfoActive: Integer;
begin
  Result := IndexOr(WCall(['info', 'active']));
end;

function TTList.InfoAnchor: Integer;
begin
  Result := IndexOr(WCall(['info', 'anchor']));
end;

function TTList.InfoDown(const Idx: TTkValue): Integer;
begin
  Result := WCall(['info', 'down', Idx]).AsInt;
end;

function TTList.InfoLeft(const Idx: TTkValue): Integer;
begin
  Result := WCall(['info', 'left', Idx]).AsInt;
end;

function TTList.InfoRight(const Idx: TTkValue): Integer;
begin
  Result := WCall(['info', 'right', Idx]).AsInt;
end;

function TTList.InfoSelection: TIntArray;
begin
  Result := GetInts(WCall(['info', 'selection']));
end;

function TTList.InfoSize: Integer;
begin
  Result := WCall(['info', 'size']).AsInt;
end;

function TTList.InfoUp(const Idx: TTkValue): Integer;
begin
  Result := WCall(['info', 'up', Idx]).AsInt;
end;

function TTList.Nearest(X: Integer; Y: Integer): Integer;
begin
  Result := WCall(['nearest', X, Y]).AsInt;
end;

procedure TTList.See(const Idx: TTkValue);
begin
  WCall(['see', Idx]);
end;

procedure TTList.SelectionClear;
begin
  WCall(['selection', 'clear']);
end;

function TTList.SelectionIncludes(const Idx: TTkValue): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['selection', 'includes', Idx]));
end;

procedure TTList.SelectionSet(const First: TTkValue);
begin
  WCall(['selection', 'set', First]);
end;

procedure TTList.SelectionSet(const First: TTkValue; const Last: TTkValue);
begin
  WCall(['selection', 'set', First, Last]);
end;

{ ---- ScrolledListBox ---- }

constructor TScrolledListBox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrolledListBox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixScrolledListBox', [], Pairs);
end;

procedure TScrolledListBox.MakeSubs(Attached: Boolean);
begin
  NewSub('listbox', 'listbox', Tkinter.TListbox);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

{ ---- ScrolledHList ---- }

constructor TScrolledHList.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrolledHList.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixScrolledHList', [], Pairs);
end;

procedure TScrolledHList.MakeSubs(Attached: Boolean);
begin
  NewSub('hlist', 'hlist', THList);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

{ ---- ScrolledText ---- }

constructor TScrolledText.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrolledText.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixScrolledText', [], Pairs);
end;

procedure TScrolledText.MakeSubs(Attached: Boolean);
begin
  NewSub('text', 'text', Tkinter.TText);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

{ ---- ScrolledTList ---- }

constructor TScrolledTList.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrolledTList.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixScrolledTList', [], Pairs);
end;

procedure TScrolledTList.MakeSubs(Attached: Boolean);
begin
  NewSub('tlist', 'tlist', TTList);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

{ ---- ScrolledWindow ---- }

constructor TScrolledWindow.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrolledWindow.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixScrolledWindow', [], Pairs);
end;

procedure TScrolledWindow.MakeSubs(Attached: Boolean);
begin
  NewSub('window', 'window', Tkinter.TFrame);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

{ ---- Balloon ---- }

constructor TBalloon.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TBalloon.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixBalloon', ['installcolormap', 'initwait',
    'statusbar', 'cursor'], Pairs);
end;

procedure TBalloon.MakeSubs(Attached: Boolean);
begin
  NewSub('label', 'label', Tkinter.TLabel, False);
  NewSub('message', 'message', Tkinter.TLabel, False);
end;

procedure TBalloon.BindWidget(Widget: TMisc; const Pairs: array of TTkValue);
begin
  WCallCat(['bind', Widget.TclName], Options(Pairs));
end;

procedure TBalloon.UnbindWidget(Widget: TMisc);
begin
  WCall(['unbind', Widget.TclName]);
end;

{ ---- ButtonBox ---- }

constructor TButtonBox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TButtonBox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixButtonBox', ['orientation'], Pairs);
end;

function TButtonBox.Add(const AName: string;
  const Pairs: array of TTkValue): string;
begin
  Result := WCallCat(['add', AName], Options(Pairs)).AsStr;
  NewSub(AName, AName, Tkinter.TButton);
end;

procedure TButtonBox.Invoke(const AName: string);
begin
  { there is no error for a name without a button }
  if HasSub(AName) then
    WCall(['invoke', AName]);
end;

{ ---- ComboBox ---- }

constructor TComboBox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TComboBox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixComboBox', ['editable', 'dropdown', 'fancy'], Pairs);
end;

procedure TComboBox.MakeSubs(Attached: Boolean);
begin
  NewSub('label', 'label', Tkinter.TLabel);
  NewSub('entry', 'entry', Tkinter.TEntry);
  NewSub('arrow', 'arrow', Tkinter.TButton);
  NewSub('slistbox', 'slistbox', TScrolledListBox);
  NewSub('tick', 'tick', Tkinter.TButton);
  NewSub('cross', 'cross', Tkinter.TButton);
end;

procedure TComboBox.AddHistory(const S: string);
begin
  WCall(['addhistory', S]);
end;

procedure TComboBox.AppendHistory(const S: string);
begin
  WCall(['appendhistory', S]);
end;

procedure TComboBox.Insert(const Idx: TTkValue; const S: string);
begin
  WCall(['insert', Idx, S]);
end;

procedure TComboBox.Pick(const Idx: TTkValue);
begin
  WCall(['pick', Idx]);
end;

{ ---- Control ---- }

constructor TControl.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TControl.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixControl', [], Pairs);
end;

procedure TControl.MakeSubs(Attached: Boolean);
begin
  NewSub('incr', 'incr', Tkinter.TButton);
  NewSub('decr', 'decr', Tkinter.TButton);
  NewSub('label', 'label', Tkinter.TLabel);
  NewSub('entry', 'entry', Tkinter.TEntry);
end;

procedure TControl.Decrement;
begin
  WCall(['decr']);
end;

procedure TControl.Increment;
begin
  WCall(['incr']);
end;

procedure TControl.Invoke;
begin
  WCall(['invoke']);
end;

procedure TControl.Update;
begin
  WCall(['update']);
end;

{ ---- DirList ---- }

constructor TDirList.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TDirList.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixDirList', [], Pairs);
end;

procedure TDirList.MakeSubs(Attached: Boolean);
begin
  NewSub('hlist', 'hlist', THList);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

procedure TDirList.ChDir(const Dir: string);
begin
  WCall(['chdir', Dir]);
end;

{ ---- DirTree ---- }

constructor TDirTree.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TDirTree.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixDirTree', [], Pairs);
end;

procedure TDirTree.MakeSubs(Attached: Boolean);
begin
  NewSub('hlist', 'hlist', THList);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

procedure TDirTree.ChDir(const Dir: string);
begin
  WCall(['chdir', Dir]);
end;

{ ---- FileComboBox ---- }

procedure TFileComboBox.MakeSubs(Attached: Boolean);
begin
  { Python makes the parts of a combo box nowhere else than here }
  NewSub('dircbx', 'dircbx', TComboBox);
end;

{ ---- DirSelectBox ---- }

constructor TDirSelectBox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TDirSelectBox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixDirSelectBox', [], Pairs);
end;

procedure TDirSelectBox.MakeSubs(Attached: Boolean);
begin
  NewSub('dirlist', 'dirlist', TDirList);
  NewSub('dircbx', 'dircbx', TFileComboBox);
end;

{ ---- ExFileSelectBox ---- }

constructor TExFileSelectBox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TExFileSelectBox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixExFileSelectBox', [], Pairs);
end;

procedure TExFileSelectBox.MakeSubs(Attached: Boolean);
begin
  NewSub('cancel', 'cancel', Tkinter.TButton);
  NewSub('ok', 'ok', Tkinter.TButton);
  NewSub('hidden', 'hidden', Tkinter.TCheckbutton);
  NewSub('types', 'types', TComboBox);
  NewSub('dir', 'dir', TComboBox);
  { Python takes another class for it in a dialog }
  if Attached then
    NewSub('dirlist', 'dirlist', TScrolledListBox)
  else
    NewSub('dirlist', 'dirlist', TDirList);
  NewSub('file', 'file', TComboBox);
  NewSub('filelist', 'filelist', TScrolledListBox);
end;

procedure TExFileSelectBox.Filter;
begin
  WCall(['filter']);
end;

procedure TExFileSelectBox.Invoke;
begin
  WCall(['invoke']);
end;

{ ---- DirSelectDialog ---- }

constructor TDirSelectDialog.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TDirSelectDialog.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixDirSelectDialog', [], Pairs);
end;

procedure TDirSelectDialog.MakeSubs(Attached: Boolean);
begin
  NewSub('dirbox', 'dirbox', TDirSelectBox);
end;

procedure TDirSelectDialog.PopUp;
begin
  WCall(['popup']);
end;

procedure TDirSelectDialog.PopDown;
begin
  WCall(['popdown']);
end;

{ ---- ExFileSelectDialog ---- }

constructor TExFileSelectDialog.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TExFileSelectDialog.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixExFileSelectDialog', [], Pairs);
end;

procedure TExFileSelectDialog.MakeSubs(Attached: Boolean);
begin
  NewSub('fsbox', 'fsbox', TExFileSelectBox);
end;

procedure TExFileSelectDialog.PopUp;
begin
  WCall(['popup']);
end;

procedure TExFileSelectDialog.PopDown;
begin
  WCall(['popdown']);
end;

{ ---- FileSelectBox ---- }

constructor TFileSelectBox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TFileSelectBox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixFileSelectBox', [], Pairs);
end;

procedure TFileSelectBox.MakeSubs(Attached: Boolean);
begin
  NewSub('dirlist', 'dirlist', TScrolledListBox);
  NewSub('filelist', 'filelist', TScrolledListBox);
  NewSub('filter', 'filter', TComboBox);
  NewSub('selection', 'selection', TComboBox);
end;

procedure TFileSelectBox.ApplyFilter;
begin
  WCall(['filter']);
end;

procedure TFileSelectBox.Invoke;
begin
  WCall(['invoke']);
end;

{ ---- StdButtonBox ---- }

constructor TStdButtonBox.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TStdButtonBox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixStdButtonBox', ['orientation'], Pairs);
end;

procedure TStdButtonBox.MakeSubs(Attached: Boolean);
begin
  NewSub('ok', 'ok', Tkinter.TButton);
  NewSub('apply', 'apply', Tkinter.TButton);
  NewSub('cancel', 'cancel', Tkinter.TButton);
  NewSub('help', 'help', Tkinter.TButton);
end;

procedure TStdButtonBox.Invoke(const AName: string);
begin
  { there is no error for a name without a button }
  if HasSub(AName) then
    WCall(['invoke', AName]);
end;

{ ---- FileSelectDialog ---- }

constructor TFileSelectDialog.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TFileSelectDialog.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixFileSelectDialog', [], Pairs);
end;

procedure TFileSelectDialog.MakeSubs(Attached: Boolean);
begin
  NewSub('btns', 'btns', TStdButtonBox);
  NewSub('fsbox', 'fsbox', TFileSelectBox);
end;

procedure TFileSelectDialog.PopUp;
begin
  WCall(['popup']);
end;

procedure TFileSelectDialog.PopDown;
begin
  WCall(['popdown']);
end;

{ ---- FileEntry ---- }

constructor TFileEntry.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TFileEntry.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixFileEntry', ['dialogtype'], Pairs);
end;

procedure TFileEntry.MakeSubs(Attached: Boolean);
begin
  NewSub('button', 'button', Tkinter.TButton);
  NewSub('entry', 'entry', Tkinter.TEntry);
end;

procedure TFileEntry.Invoke;
begin
  WCall(['invoke']);
end;

{ ---- InputOnly ---- }

constructor TInputOnly.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TInputOnly.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixInputOnly', [], Pairs);
end;

{ ---- LabelEntry ---- }

constructor TLabelEntry.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TLabelEntry.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixLabelEntry', ['labelside'], Pairs);
end;

procedure TLabelEntry.MakeSubs(Attached: Boolean);
begin
  NewSub('label', 'label', Tkinter.TLabel);
  NewSub('entry', 'entry', Tkinter.TEntry);
end;

{ ---- LabelFrame ---- }

constructor TLabelFrame.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TLabelFrame.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixLabelFrame', ['labelside'], Pairs);
end;

procedure TLabelFrame.MakeSubs(Attached: Boolean);
begin
  NewSub('label', 'label', Tkinter.TLabel);
  NewSub('frame', 'frame', Tkinter.TFrame);
end;

{ ---- Meter ---- }

constructor TMeter.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TMeter.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixMeter', [], Pairs);
end;

{ ---- PanedWindow ---- }

constructor TPanedWindow.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TPanedWindow.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixPanedWindow', ['orientation'], Pairs);
end;

function TPanedWindow.Add(const AName: string;
  const Pairs: array of TTkValue): TTixSubWidget;
begin
  WCallCat(['add', AName], Options(Pairs));
  Result := TTixSubWidget(NewSub(AName, AName, TTixSubWidget, True,
    False));
end;

procedure TPanedWindow.Delete(const AName: string);
begin
  WCall(['delete', AName]);
  DropSub(AName);
end;

procedure TPanedWindow.Forget(const AName: string);
begin
  WCall(['forget', AName]);
end;

function TPanedWindow.PaneCGet(const AName: string;
  const Option: string): TTkValue;
begin
  Result := WCall(['panecget', AName, Option]);
end;

function TPanedWindow.PaneConfigure(const AName: string): TTkValue;
begin
  Result := GetConfigure([FW, 'paneconfigure', AName]);
end;

procedure TPanedWindow.PaneConfigure(const AName: string;
  const Pairs: array of TTkValue);
begin
  WCallCat(['paneconfigure', AName], Options(Pairs));
end;

function TPanedWindow.Panes: TMiscArray;
begin
  Result := SubwidgetsOf(WCall(['panes']));
end;

{ ---- ListNoteBook ---- }

constructor TListNoteBook.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TListNoteBook.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixListNoteBook', [], Pairs);
end;

procedure TListNoteBook.MakeSubs(Attached: Boolean);
begin
  NewSub('pane', 'pane', TPanedWindow, False);
  NewSub('hlist', 'hlist', THList);
  NewSub('shlist', 'shlist', TScrolledHList);
end;

function TListNoteBook.Add(const AName: string;
  const Pairs: array of TTkValue): TTixSubWidget;
begin
  WCallCat(['add', AName], Options(Pairs));
  Result := TTixSubWidget(NewSub(AName, AName, TTixSubWidget));
end;

function TListNoteBook.Page(const AName: string): TMisc;
begin
  Result := Subwidget(AName);
end;

function TListNoteBook.Pages: TMiscArray;
begin
  Result := SubwidgetsOf(WCall(['pages']));
end;

procedure TListNoteBook.RaisePage(const AName: string);
begin
  WCall(['raise', AName]);
end;

{ ---- NoteBook ---- }

constructor TNoteBook.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TNoteBook.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixNoteBook', [], Pairs);
end;

procedure TNoteBook.MakeSubs(Attached: Boolean);
begin
  NewSub('nbframe', 'nbframe', TTixSubWidget, False);
end;

function TNoteBook.Add(const AName: string;
  const Pairs: array of TTkValue): TTixSubWidget;
begin
  WCallCat(['add', AName], Options(Pairs));
  Result := TTixSubWidget(NewSub(AName, AName, TTixSubWidget));
end;

procedure TNoteBook.Delete(const AName: string);
begin
  WCall(['delete', AName]);
  DropSub(AName);
end;

function TNoteBook.Page(const AName: string): TMisc;
begin
  Result := Subwidget(AName);
end;

function TNoteBook.Pages: TMiscArray;
begin
  Result := SubwidgetsOf(WCall(['pages']));
end;

procedure TNoteBook.RaisePage(const AName: string);
begin
  WCall(['raise', AName]);
end;

function TNoteBook.Raised: string;
begin
  Result := WCall(['raised']).AsStr;
end;

{ ---- NoteBookFrame ---- }

{ ---- OptionMenu ---- }

constructor TOptionMenu.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TOptionMenu.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixOptionMenu', [], Pairs);
end;

procedure TOptionMenu.MakeSubs(Attached: Boolean);
begin
  NewSub('menubutton', 'menubutton', Tkinter.TMenubutton);
  NewSub('menu', 'menu', Tkinter.TMenu);
end;

procedure TOptionMenu.AddCommand(const AName: string;
  const Pairs: array of TTkValue);
begin
  WCallCat(['add', 'command', AName], Options(Pairs));
end;

procedure TOptionMenu.AddSeparator(const AName: string;
  const Pairs: array of TTkValue);
begin
  WCallCat(['add', 'separator', AName], Options(Pairs));
end;

procedure TOptionMenu.Delete(const AName: string);
begin
  WCall(['delete', AName]);
end;

procedure TOptionMenu.Disable(const AName: string);
begin
  WCall(['disable', AName]);
end;

procedure TOptionMenu.Enable(const AName: string);
begin
  WCall(['enable', AName]);
end;

{ ---- PopupMenu ---- }

constructor TPopupMenu.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TPopupMenu.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixPopupMenu', [], Pairs);
end;

procedure TPopupMenu.MakeSubs(Attached: Boolean);
begin
  NewSub('menubutton', 'menubutton', Tkinter.TMenubutton);
  NewSub('menu', 'menu', Tkinter.TMenu);
end;

procedure TPopupMenu.BindWidget(Widget: TMisc);
begin
  WCall(['bind', Widget.TclName]);
end;

procedure TPopupMenu.UnbindWidget(Widget: TMisc);
begin
  WCall(['unbind', Widget.TclName]);
end;

procedure TPopupMenu.PostWidget(Widget: TMisc; X, Y: Integer);
begin
  WCall(['post', Widget.TclName, X, Y]);
end;

{ ---- ResizeHandle ---- }

constructor TResizeHandle.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TResizeHandle.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixResizeHandle', ['command', 'cursorfg', 'cursorbg',
    'handlesize', 'hintcolor', 'hintwidth', 'x', 'y'], Pairs);
end;

procedure TResizeHandle.AttachWidget(Widget: TMisc);
begin
  WCall(['attachwidget', Widget.TclName]);
end;

procedure TResizeHandle.DetachWidget(Widget: TMisc);
begin
  WCall(['detachwidget', Widget.TclName]);
end;

procedure TResizeHandle.Hide(Widget: TMisc);
begin
  WCall(['hide', Widget.TclName]);
end;

procedure TResizeHandle.Show(Widget: TMisc);
begin
  WCall(['show', Widget.TclName]);
end;

{ ---- Select ---- }

constructor TSelect.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TSelect.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixSelect', ['allowzero', 'radio', 'orientation',
    'labelside'], Pairs);
end;

procedure TSelect.MakeSubs(Attached: Boolean);
begin
  NewSub('label', 'label', Tkinter.TLabel);
end;

function TSelect.Add(const AName: string;
  const Pairs: array of TTkValue): Tkinter.TButton;
begin
  WCallCat(['add', AName], Options(Pairs));
  Result := Tkinter.TButton(NewSub(AName, AName, Tkinter.TButton));
end;

procedure TSelect.Invoke(const AName: string);
begin
  WCall(['invoke', AName]);
end;

{ ---- Shell ---- }

constructor TShell.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TShell.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixShell', ['title'], Pairs);
end;

{ ---- DialogShell ---- }

constructor TDialogShell.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TDialogShell.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixDialogShell', ['title', 'mapped', 'minheight',
    'minwidth', 'parent', 'transient'], Pairs);
end;

procedure TDialogShell.PopDown;
begin
  WCall(['popdown']);
end;

procedure TDialogShell.PopUp;
begin
  WCall(['popup']);
end;

procedure TDialogShell.Center;
begin
  WCall(['center']);
end;

{ ---- Tree ---- }

constructor TTree.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TTree.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixTree', [], Pairs);
end;

procedure TTree.MakeSubs(Attached: Boolean);
begin
  NewSub('hlist', 'hlist', THList);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

procedure TTree.AutoSetMode;
begin
  WCall(['autosetmode']);
end;

procedure TTree.Close(const EntryPath: string);
begin
  WCall(['close', EntryPath]);
end;

function TTree.GetMode(const EntryPath: string): string;
begin
  Result := WCall(['getmode', EntryPath]).AsStr;
end;

procedure TTree.Open(const EntryPath: string);
begin
  WCall(['open', EntryPath]);
end;

procedure TTree.SetMode(const EntryPath: string; const Mode: string);
begin
  WCall(['setmode', EntryPath, Mode]);
end;

{ ---- CheckList ---- }

constructor TCheckList.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TCheckList.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixCheckList', ['radio'], Pairs);
end;

procedure TCheckList.MakeSubs(Attached: Boolean);
begin
  NewSub('hlist', 'hlist', THList);
  NewSub('vsb', 'vsb', Tkinter.TScrollbar);
  NewSub('hsb', 'hsb', Tkinter.TScrollbar);
end;

procedure TCheckList.AutoSetMode;
begin
  WCall(['autosetmode']);
end;

procedure TCheckList.Close(const EntryPath: string);
begin
  WCall(['close', EntryPath]);
end;

function TCheckList.GetMode(const EntryPath: string): string;
begin
  Result := WCall(['getmode', EntryPath]).AsStr;
end;

procedure TCheckList.Open(const EntryPath: string);
begin
  WCall(['open', EntryPath]);
end;

function TCheckList.GetSelection(const Mode: string): TStringArray;
begin
  Result := FTk.SplitStrings(WCall(['getselection', Mode]));
end;

function TCheckList.GetStatus(const EntryPath: string): string;
begin
  Result := WCall(['getstatus', EntryPath]).AsStr;
end;

procedure TCheckList.SetStatus(const EntryPath: string; const Mode: string);
begin
  WCall(['setstatus', EntryPath, Mode]);
end;

{ ---- CObjView ---- }

{ ---- Grid ---- }

constructor TGrid.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TGrid.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixGrid', [], Pairs);
end;

procedure TGrid.AnchorClear;
begin
  WCall(['anchor', 'clear']);
end;

function TGrid.AnchorGet: TIntArray;
begin
  Result := GetInts(WCall(['anchor', 'get']));
end;

procedure TGrid.AnchorSet(X: Integer; Y: Integer);
begin
  WCall(['anchor', 'set', X, Y]);
end;

procedure TGrid.DeleteRow(const First: TTkValue);
begin
  WCall(['delete', 'row', First]);
end;

procedure TGrid.DeleteRow(const First: TTkValue; const Last: TTkValue);
begin
  WCall(['delete', 'row', First, Last]);
end;

procedure TGrid.DeleteColumn(const First: TTkValue);
begin
  WCall(['delete', 'column', First]);
end;

procedure TGrid.DeleteColumn(const First: TTkValue; const Last: TTkValue);
begin
  WCall(['delete', 'column', First, Last]);
end;

procedure TGrid.EditApply;
begin
  WCall(['edit', 'apply']);
end;

procedure TGrid.EditSet(X: Integer; Y: Integer);
begin
  WCall(['edit', 'set', X, Y]);
end;

function TGrid.EntryCGet(X, Y: Integer; const Option: string): TTkValue;
begin
  if Copy(Option, 1, 1) = '-' then
    Result := WCall(['entrycget', X, Y, Option])
  else
    Result := WCall(['entrycget', X, Y, '-' + Option]);
end;

function TGrid.EntryConfigure(X, Y: Integer;
  const Pairs: array of TTkValue): TTkValue;
begin
  Result := DoConfigure(['entryconfigure', X, Y], Pairs);
end;

function TGrid.InfoExists(X: Integer; Y: Integer): Boolean;
begin
  Result := FTk.GetBoolean(WCall(['info', 'exists', X, Y]));
end;

function TGrid.InfoBBox(X: Integer; Y: Integer): TIntArray;
begin
  Result := GetInts(WCall(['info', 'bbox', X, Y]));
end;

procedure TGrid.MoveColumn(First: Integer; Last: Integer; Offset: Integer);
begin
  WCall(['move', 'column', First, Last, Offset]);
end;

procedure TGrid.MoveRow(First: Integer; Last: Integer; Offset: Integer);
begin
  WCall(['move', 'row', First, Last, Offset]);
end;

function TGrid.Nearest(X: Integer; Y: Integer): TIntArray;
begin
  Result := GetInts(WCall(['nearest', X, Y]));
end;

procedure TGrid.SetValue(X, Y: Integer; const ItemType: string;
  const Pairs: array of TTkValue);
begin
  if ItemType = '' then
    WCallCat(['set', X, Y], Options(Pairs))
  else
    WCallCat(['set', X, Y, '-itemtype', ItemType], Options(Pairs));
end;

function TGrid.SizeColumn(const Idx: TTkValue;
  const Pairs: array of TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCallCat(['size', 'column', Idx],
    Options(Pairs)));
end;

function TGrid.SizeRow(const Idx: TTkValue;
  const Pairs: array of TTkValue): TStringArray;
begin
  Result := FTk.SplitStrings(WCallCat(['size', 'row', Idx],
    Options(Pairs)));
end;

procedure TGrid.Unset(X: Integer; Y: Integer);
begin
  WCall(['unset', X, Y]);
end;

{ ---- ScrolledGrid ---- }

constructor TScrolledGrid.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrolledGrid.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  BuildTix(AMaster, 'tixScrolledGrid', [], Pairs);
end;

{ ---- Functions ---- }

function OptionName(Widget: TMisc): string;
begin
  Result := Widget.Tk.Call(['tixOptionName', Widget.TclName]).AsStr;
end;

function FileTypeList(const Types: TTkValue): string;
var
  N: Integer;
begin
  Result := '';
  for N := 0 to Types.Count - 1 do
    Result := Result + '{{' + Types.KeyAt(N) + '} {' + Types.KeyAt(N) +
      ' - ' + Types.ValueAt(N).AsStr + '}} ';
end;

end.
