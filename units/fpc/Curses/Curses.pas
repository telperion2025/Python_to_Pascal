unit Curses;

{ Curses - Free Pascal port of Python's package curses.

  Translated from CPython 3.12: Modules/_cursesmodule.c,
  Modules/_curses_panel.c and Lib/curses with panel, textpad and ascii. It
  works with the ncurses library of the system, libncursesw and libpanelw,
  which is loaded when it is first needed; CursesAvailable tells whether it
  is there.

  Windows: as in Python for Windows, there is no curses. Everything that
  needs the library raises ECursesError there. The reader of terminfo files
  at the end of the interface, TTerminfo and the TParm for texts, and the
  functions for ASCII work everywhere.

  Adaptations:
  - Characters and strings are TCursesArg, made from a number (int), a
    string (str, in UTF-8) or CursesBytes (bytes).
  - LINES, COLS, COLORS, COLOR_PAIRS and the ACS_ characters are variables,
    0 before InitScr and StartColor.
  - InitScr, StartColor and Wrapper are those of the package. Python sets
    LC_CTYPE from the environment at its start; here that happens when the
    library is loaded, if it is still "C".
  - The names of curses.ascii begin with Ascii and ASCII_, its functions
    take a number or a str. resize_term() is ResizeTermOnly, and
    textpad.rectangle() is TextRectangle.
  - Windows and panels are deleted by Free, not when the last reference has
    gone.
  - The library is ncurses 6 with wide characters, whose chtype has 32
    bits.
  - has_key.has_key(), the emulation for a library without has_key(), is
    HasKeyEmulated.
  - The library is not made for more than one thread.
  - TTerminfo takes the bytes of a compiled terminfo entry and has tigetstr,
    tigetnum and tigetflag of it without a library. Its TParm has texts as
    parameters: a directive for numbers reads the text as one. Cancelled
    strings are absent. The names are the short ones like 'cup'.
  - The constants are those of ncurses 6. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors;

{$I cursesconsts.inc}
{$I cursescaps.inc}
{$I cursesaliases.inc}

type
  { curses.error }
  ECursesError = class(EPyError)
  public
    function PyName: string; override;
  end;
  { curses.panel.error }
  ECursesPanelError = class(EPyError)
  public
    function PyName: string; override;
  end;

  TCursesArgKind = (caInt, caStr, caBytes);

  { a character or a string for the screen: an int, a str (in UTF-8) or
    bytes. Numbers and strings convert by themselves; CursesBytes makes
    bytes. }
  TCursesArg = record
    Kind: TCursesArgKind;
    Number: Int64;
    Text: string;
  end;

operator := (Number: Int64): TCursesArg;
operator := (const Text: string): TCursesArg;
function CursesBytes(const Text: string): TCursesArg;

type
  { a window. Free it to delete the window; the screen itself stays. Free a
    window before the one that it is a part of. }
  TCursesWindow = class
  private
    FWin: Pointer;
    FEncoding: string;
    procedure SetEncoding(const Value: string);
    procedure Check0(const Name: string);
    procedure Check1(const Name: string; Value: Integer);
    function IsPad: Boolean;
    procedure GetPair(const Name: string; out Y, X: Integer);
    procedure AddText(const Text: TCursesArg; N: Integer; Y, X: PInteger;
      Attr: PInt64; Insert: Boolean);
    procedure AddOne(const Ch: TCursesArg; Y, X: PInteger; Attr: Int64);
    procedure Line(const Name: string; const Ch: TCursesArg; N: Integer;
      Y, X: PInteger; Attr: Int64);
    procedure DoChgAt(N: Integer; Attr: Int64; Y, X: PInteger);
    function ReadStr(const Name: string; N: Integer; Y, X: PInteger): string;
    function KeyText(Key: Integer): string;
    function WideKey(Status: Integer; Key: LongWord): TCursesArg;
    procedure CopyTo(const Name: string; Dest: TCursesWindow;
      const Area: array of Integer; Over: Integer);
  public
    { for the functions of the unit: a WINDOW * }
    constructor Create(AWin: Pointer; const AEncoding: string = '');
    destructor Destroy; override;
    procedure AddCh(const Ch: TCursesArg);
    procedure AddCh(const Ch: TCursesArg; Attr: Int64);
    procedure AddCh(Y, X: Integer; const Ch: TCursesArg);
    procedure AddCh(Y, X: Integer; const Ch: TCursesArg; Attr: Int64);
    procedure AddNStr(const Str: TCursesArg; N: Integer);
    procedure AddNStr(const Str: TCursesArg; N: Integer; Attr: Int64);
    procedure AddNStr(Y, X: Integer; const Str: TCursesArg; N: Integer);
    procedure AddNStr(Y, X: Integer; const Str: TCursesArg; N: Integer;
      Attr: Int64);
    procedure AddStr(const Str: TCursesArg);
    procedure AddStr(const Str: TCursesArg; Attr: Int64);
    procedure AddStr(Y, X: Integer; const Str: TCursesArg);
    procedure AddStr(Y, X: Integer; const Str: TCursesArg; Attr: Int64);
    procedure AttrOff(Attr: Int64);
    procedure AttrOn(Attr: Int64);
    procedure AttrSet(Attr: Int64);
    procedure Bkgd(const Ch: TCursesArg; Attr: Int64 = A_NORMAL);
    procedure BkgdSet(const Ch: TCursesArg; Attr: Int64 = A_NORMAL);
    { 0 stands for the default character }
    procedure Border;
    procedure Border(const Ls, Rs, Ts, Bs, Tl, Tr, Bl, Br: TCursesArg);
    procedure Box;
    procedure Box(const VerCh, HorCh: TCursesArg);
    procedure ChgAt(Attr: Int64);
    procedure ChgAt(N: Integer; Attr: Int64);
    procedure ChgAt(Y, X: Integer; Attr: Int64);
    procedure ChgAt(Y, X, N: Integer; Attr: Int64);
    procedure Clear;
    procedure ClearOk(Yes: Boolean);
    procedure ClrToBot;
    procedure ClrToEol;
    procedure CurSyncUp;
    procedure DelCh;
    procedure DelCh(Y, X: Integer);
    procedure DeleteLn;
    function DerWin(BeginY, BeginX: Integer): TCursesWindow;
    function DerWin(NLines, NCols, BeginY, BeginX: Integer): TCursesWindow;
    procedure EchoChar(const Ch: TCursesArg; Attr: Int64 = A_NORMAL);
    function Enclose(Y, X: Integer): Boolean;
    procedure Erase;
    procedure GetBegYx(out Y, X: Integer);
    function GetBkgd: LongWord;
    { -1 without input }
    function GetCh: Integer;
    function GetCh(Y, X: Integer): Integer;
    { a character, or the name of a special key }
    function GetKey: string;
    function GetKey(Y, X: Integer): string;
    procedure GetMaxYx(out Y, X: Integer);
    procedure GetParYx(out Y, X: Integer);
    { bytes }
    function GetStr: string;
    function GetStr(N: Integer): string;
    function GetStr(Y, X: Integer): string;
    function GetStr(Y, X, N: Integer): string;
    { a character as str, or a special key as int }
    function GetWch: TCursesArg;
    function GetWch(Y, X: Integer): TCursesArg;
    procedure GetYx(out Y, X: Integer);
    procedure HLine(const Ch: TCursesArg; N: Integer);
    procedure HLine(const Ch: TCursesArg; N: Integer; Attr: Int64);
    procedure HLine(Y, X: Integer; const Ch: TCursesArg; N: Integer);
    procedure HLine(Y, X: Integer; const Ch: TCursesArg; N: Integer;
      Attr: Int64);
    procedure IdcOk(Yes: Boolean);
    procedure IdlOk(Yes: Boolean);
    procedure ImmedOk(Yes: Boolean);
    { the character with its attributes }
    function InCh: LongWord;
    function InCh(Y, X: Integer): LongWord;
    procedure InsCh(const Ch: TCursesArg);
    procedure InsCh(const Ch: TCursesArg; Attr: Int64);
    procedure InsCh(Y, X: Integer; const Ch: TCursesArg);
    procedure InsCh(Y, X: Integer; const Ch: TCursesArg; Attr: Int64);
    procedure InsDelLn(NLines: Integer);
    procedure InsertLn;
    procedure InsNStr(const Str: TCursesArg; N: Integer);
    procedure InsNStr(const Str: TCursesArg; N: Integer; Attr: Int64);
    procedure InsNStr(Y, X: Integer; const Str: TCursesArg; N: Integer);
    procedure InsNStr(Y, X: Integer; const Str: TCursesArg; N: Integer;
      Attr: Int64);
    procedure InsStr(const Str: TCursesArg);
    procedure InsStr(const Str: TCursesArg; Attr: Int64);
    procedure InsStr(Y, X: Integer; const Str: TCursesArg);
    procedure InsStr(Y, X: Integer; const Str: TCursesArg; Attr: Int64);
    { bytes }
    function InStr: string;
    function InStr(N: Integer): string;
    function InStr(Y, X: Integer): string;
    function InStr(Y, X, N: Integer): string;
    function IsLineTouched(LineNo: Integer): Boolean;
    function IsWinTouched: Boolean;
    procedure Keypad(Yes: Boolean);
    procedure LeaveOk(Yes: Boolean);
    procedure Move(NewY, NewX: Integer);
    procedure MvDerWin(Y, X: Integer);
    procedure MvWin(NewY, NewX: Integer);
    procedure NoDelay(Yes: Boolean);
    procedure NoTimeout(Yes: Boolean);
    { the six numbers are for a pad }
    procedure NoutRefresh;
    procedure NoutRefresh(PMinRow, PMinCol, SMinRow, SMinCol, SMaxRow,
      SMaxCol: Integer);
    procedure Overlay(Dest: TCursesWindow);
    procedure Overlay(Dest: TCursesWindow; SMinRow, SMinCol, DMinRow,
      DMinCol, DMaxRow, DMaxCol: Integer);
    procedure Overwrite(Dest: TCursesWindow);
    procedure Overwrite(Dest: TCursesWindow; SMinRow, SMinCol, DMinRow,
      DMinCol, DMaxRow, DMaxCol: Integer);
    procedure PutWin(Dest: TStream);
    procedure RedrawLn(Beg, Num: Integer);
    procedure RedrawWin;
    procedure Refresh;
    procedure Refresh(PMinRow, PMinCol, SMinRow, SMinCol, SMaxRow,
      SMaxCol: Integer);
    procedure Resize(NLines, NCols: Integer);
    procedure Scroll;
    procedure Scroll(NLines: Integer);
    procedure ScrollOk(Yes: Boolean);
    procedure SetScrReg(Top, Bottom: Integer);
    procedure StandEnd;
    procedure StandOut;
    function SubPad(BeginY, BeginX: Integer): TCursesWindow;
    function SubPad(NLines, NCols, BeginY, BeginX: Integer): TCursesWindow;
    function SubWin(BeginY, BeginX: Integer): TCursesWindow;
    function SubWin(NLines, NCols, BeginY, BeginX: Integer): TCursesWindow;
    procedure SyncDown;
    procedure SyncOk(Yes: Boolean);
    procedure SyncUp;
    procedure Timeout(Delay: Integer);
    procedure TouchLine(Start, Count: Integer);
    procedure TouchLine(Start, Count: Integer; Changed: Boolean);
    procedure TouchWin;
    procedure UntouchWin;
    procedure VLine(const Ch: TCursesArg; N: Integer);
    procedure VLine(const Ch: TCursesArg; N: Integer; Attr: Int64);
    procedure VLine(Y, X: Integer; const Ch: TCursesArg; N: Integer);
    procedure VLine(Y, X: Integer; const Ch: TCursesArg; N: Integer;
      Attr: Int64);
    { for characters that are given as str }
    property Encoding: string read FEncoding write SetEncoding;
    { WINDOW *, for functions that are not here }
    property Handle: Pointer read FWin;
  end;

  { curses.panel }
  TCursesPanel = class
  private
    FPanel: Pointer;
    FWindow: TCursesWindow;
    FUserPtr: Pointer;
  public
    { new_panel(). The window stays the caller's; free the panel first. }
    constructor Create(AWindow: TCursesWindow);
    destructor Destroy; override;
    { nil if there is none }
    function Above: TCursesPanel;
    function Below: TCursesPanel;
    procedure Bottom;
    function Hidden: Boolean;
    procedure Hide;
    procedure Move(Y, X: Integer);
    procedure Replace(AWindow: TCursesWindow);
    procedure SetUserPtr(Ptr: Pointer);
    procedure Show;
    procedure Top;
    function UserPtr: Pointer;
    property Window: TCursesWindow read FWindow;
  end;

  { gives another key for one; 0 leaves it out }
  TTextboxValidate = function(Key: Integer): Integer;
  TTextboxValidateMethod = function(Key: Integer): Integer of object;

  { curses.textpad.Textbox: an editor in a window, with keys like Emacs }
  TTextbox = class
  private
    FWin: TCursesWindow;
    FMaxY, FMaxX, FLastCmd: Integer;
    procedure UpdateMaxYx;
    function EndOfLine(Y: Integer): Integer;
    procedure InsertPrintableChar(Key: Int64);
    function DoEdit(Validate: TTextboxValidate;
      Method: TTextboxValidateMethod): string;
  public
    InsertMode: Boolean;
    StripSpaces: Boolean;
    constructor Create(AWin: TCursesWindow; AInsertMode: Boolean = False);
    { one editing command; False ends the editing }
    function DoCommand(Key: Integer): Boolean;
    { the contents of the window }
    function Gather: string;
    { reads keys until Ctrl-G, and gives the contents }
    function Edit(Validate: TTextboxValidate = nil): string;
    function Edit(Validate: TTextboxValidateMethod): string;
    property Win: TCursesWindow read FWin;
    { the last key, or -1 }
    property LastCmd: Integer read FLastCmd;
  end;

  TMouseEvent = record
    Id, X, Y, Z: Integer;
    BState: LongWord;
  end;

  TCursesMain = procedure(StdScr: TCursesWindow);
  TCursesMainMethod = procedure(StdScr: TCursesWindow) of object;

var
  { set by InitScr, and by the functions that change the size }
  LINES: Integer = 0;
  COLS: Integer = 0;
  { set by StartColor }
  COLORS: Integer = 0;
  COLOR_PAIRS: Integer = 0;
  { set by InitScr }
  ACS_ULCORNER, ACS_LLCORNER, ACS_URCORNER, ACS_LRCORNER, ACS_LTEE,
  ACS_RTEE, ACS_BTEE, ACS_TTEE, ACS_HLINE, ACS_VLINE, ACS_PLUS, ACS_S1,
  ACS_S9, ACS_DIAMOND, ACS_CKBOARD, ACS_DEGREE, ACS_PLMINUS, ACS_BULLET,
  ACS_LARROW, ACS_RARROW, ACS_DARROW, ACS_UARROW, ACS_BOARD, ACS_LANTERN,
  ACS_BLOCK, ACS_BSSB, ACS_SSBB, ACS_BBSS, ACS_SBBS, ACS_SBSS, ACS_SSSB,
  ACS_SSBS, ACS_BSSS, ACS_BSBS, ACS_SBSB, ACS_SSSS, ACS_S3, ACS_S7,
  ACS_LEQUAL, ACS_GEQUAL, ACS_PI, ACS_NEQUAL, ACS_STERLING: LongWord;

{ whether there is a curses library }
function CursesAvailable: Boolean;
{ ncurses_version }
procedure NCursesVersion(out Major, Minor, Patch: Integer);

const
  { curses.version and curses.panel.version }
  CURSES_VERSION = '2.2';
  CURSES_PANEL_VERSION = '2.1';

{ ---- the functions of the module, by their names ---- }

{ The caller frees the window, but that does not touch the screen. }
function InitScr: TCursesWindow;
procedure EndWin;
{ InitScr, the usual modes and colors, then Func; at the end, or after an
  exception, the terminal is as before. The window is freed. }
procedure Wrapper(Func: TCursesMain);
procedure Wrapper(Func: TCursesMainMethod);
{ Term is '' for the variable TERM of the environment, and Fd is -1 for the
  standard output }
procedure SetupTerm(const Term: string = ''; Fd: Integer = -1);
function NewPad(NLines, NCols: Integer): TCursesWindow;
function NewWin(NLines, NCols: Integer; BeginY: Integer = 0;
  BeginX: Integer = 0): TCursesWindow;
{ what PutWin wrote }
function GetWin(Source: TStream): TCursesWindow;

function BaudRate: Integer;
procedure Beep;
function CanChangeColor: Boolean;
procedure CBreak(Flag: Boolean = True);
procedure ColorContent(ColorNumber: Integer; out R, G, B: Integer);
function ColorPair(PairNumber: Integer): Integer;
function CursSet(Visibility: Integer): Integer;
procedure DefProgMode;
procedure DefShellMode;
procedure DelayOutput(Ms: Integer);
procedure DoUpdate;
procedure Echo(Flag: Boolean = True);
function EraseChar: Char;
procedure Filter;
procedure Flash;
procedure FlushInp;
function GetEscDelay: Integer;
function GetMouse: TMouseEvent;
procedure GetSyx(out Y, X: Integer);
function GetTabSize: Integer;
procedure HalfDelay(Tenths: Byte);
function HasColors: Boolean;
function HasExtendedColorSupport: Boolean;
function HasIc: Boolean;
function HasIl: Boolean;
function HasKey(Key: Integer): Boolean;
{ curses.has_key.has_key(): the emulation in Python, which asks the
  description of the terminal and needs only SetupTerm }
function HasKeyEmulated(Key: Integer): Boolean;
procedure InitColor(ColorNumber, R, G, B: Integer);
procedure InitPair(PairNumber, Fg, Bg: Integer);
procedure IntrFlush(Flag: Boolean);
function IsEndWin: Boolean;
function IsTermResized(NLines, NCols: Integer): Boolean;
function KeyName(Key: Integer): string;
function KillChar: Char;
function LongName: string;
procedure Meta(Yes: Boolean);
procedure MouseInterval(Interval: Integer);
procedure MouseMask(NewMask: LongWord; out AvailMask, OldMask: LongWord);
function MouseMask(NewMask: LongWord): LongWord;
function NapMs(Ms: Integer): Integer;
procedure Nl(Flag: Boolean = True);
procedure NoCBreak;
procedure NoEcho;
procedure NoNl;
procedure NoQiFlush;
procedure NoRaw;
procedure PairContent(PairNumber: Integer; out Fg, Bg: Integer);
function PairNumber(Attr: Int64): Integer;
procedure PutP(const Str: string);
procedure QiFlush(Flag: Boolean = True);
procedure Raw(Flag: Boolean = True);
procedure ResetProgMode;
procedure ResetShellMode;
procedure ResetTty;
procedure ResizeTerm(NLines, NCols: SmallInt);
{ resize_term() }
procedure ResizeTermOnly(NLines, NCols: SmallInt);
procedure SaveTty;
procedure SetEscDelay(Ms: Integer);
procedure SetSyx(Y, X: Integer);
procedure SetTabSize(Size: Integer);
procedure StartColor;
function TermAttrs: LongWord;
function TermName: string;
function TigetFlag(const CapName: string): Integer;
function TigetNum(const CapName: string): Integer;
{ False if the terminal does not have it, None in Python }
function TigetStr(const CapName: string; out Value: string): Boolean;
function TParm(const Str: string; I1: Integer; I2: Integer = 0;
  I3: Integer = 0; I4: Integer = 0; I5: Integer = 0; I6: Integer = 0;
  I7: Integer = 0; I8: Integer = 0; I9: Integer = 0): string;
procedure TypeAhead(Fd: Integer);
function UnCtrl(const Ch: TCursesArg): string;
procedure UngetCh(const Ch: TCursesArg);
procedure UngetMouse(Id, X, Y, Z: Integer; BState: LongWord);
procedure UngetWch(const Ch: TCursesArg);
procedure UpdateLinesCols;
procedure UseDefaultColors;
procedure UseEnv(Flag: Boolean);

{ ---- curses.panel ---- }

function NewPanel(Window: TCursesWindow): TCursesPanel;
{ nil if there is none }
function BottomPanel: TCursesPanel;
function TopPanel: TCursesPanel;
procedure UpdatePanels;

{ ---- curses.textpad ---- }

procedure TextRectangle(Win: TCursesWindow; UlY, UlX, LrY, LrX: Integer);

{ ---- curses.ascii ---- }

const
  ASCII_NUL = 0;
  ASCII_SOH = 1;
  ASCII_STX = 2;
  ASCII_ETX = 3;
  ASCII_EOT = 4;
  ASCII_ENQ = 5;
  ASCII_ACK = 6;
  ASCII_BEL = 7;
  ASCII_BS = 8;
  ASCII_TAB = 9;
  ASCII_HT = 9;
  ASCII_LF = 10;
  ASCII_NL = 10;
  ASCII_VT = 11;
  ASCII_FF = 12;
  ASCII_CR = 13;
  ASCII_SO = 14;
  ASCII_SI = 15;
  ASCII_DLE = 16;
  ASCII_DC1 = 17;
  ASCII_DC2 = 18;
  ASCII_DC3 = 19;
  ASCII_DC4 = 20;
  ASCII_NAK = 21;
  ASCII_SYN = 22;
  ASCII_ETB = 23;
  ASCII_CAN = 24;
  ASCII_EM = 25;
  ASCII_SUB = 26;
  ASCII_ESC = 27;
  ASCII_FS = 28;
  ASCII_GS = 29;
  ASCII_RS = 30;
  ASCII_US = 31;
  ASCII_SP = 32;
  ASCII_DEL = 127;

  ASCII_CONTROLNAMES: array[0..32] of string = (
    'NUL', 'SOH', 'STX', 'ETX', 'EOT', 'ENQ', 'ACK', 'BEL',
    'BS', 'HT', 'LF', 'VT', 'FF', 'CR', 'SO', 'SI',
    'DLE', 'DC1', 'DC2', 'DC3', 'DC4', 'NAK', 'SYN', 'ETB',
    'CAN', 'EM', 'SUB', 'ESC', 'FS', 'GS', 'RS', 'US',
    'SP');

{ of a character's number }
function AsciiIsAlnum(C: Int64): Boolean;
function AsciiIsAlpha(C: Int64): Boolean;
function AsciiIsAscii(C: Int64): Boolean;
function AsciiIsBlank(C: Int64): Boolean;
function AsciiIsCntrl(C: Int64): Boolean;
function AsciiIsCtrl(C: Int64): Boolean;
function AsciiIsDigit(C: Int64): Boolean;
function AsciiIsGraph(C: Int64): Boolean;
function AsciiIsLower(C: Int64): Boolean;
function AsciiIsMeta(C: Int64): Boolean;
function AsciiIsPrint(C: Int64): Boolean;
function AsciiIsPunct(C: Int64): Boolean;
function AsciiIsSpace(C: Int64): Boolean;
function AsciiIsUpper(C: Int64): Boolean;
function AsciiIsXDigit(C: Int64): Boolean;
{ ascii.ascii(), ascii.ctrl() and ascii.alt() }
function AsciiAscii(C: Int64): Int64;
function AsciiCtrl(C: Int64): Int64;
function AsciiAlt(C: Int64): Int64;
function AsciiUnCtrl(C: Int64): string;
{ the same of a str with one character; EPyTypeError for other lengths.
  AsciiAscii, AsciiCtrl and AsciiAlt give a character then. }
function AsciiIsAlnum(const C: string): Boolean;
function AsciiIsAlpha(const C: string): Boolean;
function AsciiIsAscii(const C: string): Boolean;
function AsciiIsBlank(const C: string): Boolean;
function AsciiIsCntrl(const C: string): Boolean;
function AsciiIsCtrl(const C: string): Boolean;
function AsciiIsDigit(const C: string): Boolean;
function AsciiIsGraph(const C: string): Boolean;
function AsciiIsLower(const C: string): Boolean;
function AsciiIsMeta(const C: string): Boolean;
function AsciiIsPrint(const C: string): Boolean;
function AsciiIsPunct(const C: string): Boolean;
function AsciiIsSpace(const C: string): Boolean;
function AsciiIsUpper(const C: string): Boolean;
function AsciiIsXDigit(const C: string): Boolean;
function AsciiAscii(const C: string): string;
function AsciiCtrl(const C: string): string;
function AsciiAlt(const C: string): string;
function AsciiUnCtrl(const C: string): string;

{ ---- terminfo without a library ---- }

type
  TTerminfo = class
  private
    FNames: string;
    FBools: array of Byte;
    FNums: array of Int64;
    FStrVals: TStringArray;
    FStrPresent: array of Boolean;
    FExtBoolNames: TStringArray;
    FExtBoolVals: array of Byte;
    FExtNumNames: TStringArray;
    FExtNumVals: array of Int64;
    FExtStrNames: TStringArray;
    FExtStrVals: TStringArray;
    FExtStrPresent: array of Boolean;
    function FindStd(const Cap: string;
      Section: Integer): Integer;
    function FindExt(const Cap: string;
      Section: Integer): Integer;
  public
    constructor Create;
    property Names: string read FNames;
    procedure Parse(const Data: TByteArray);
    function TigetStr(const Cap: string;
      out Value: string): Boolean;
    function TigetNum(const Cap: string): Int64;
    function TigetFlag(const Cap: string): Integer;
  end;

function SetupTermFromBytes(const Data: TByteArray): TTerminfo;
function TParm(const Fmt: string;
  const Params: TStringArray): string; overload;

implementation

uses
  Math, DynLibs, StringX, Codecs, Locale, PyStr;

{$I curseslib.inc}

{ ---- terminfo without a library ---- }

function ReadU16LE(const Data: TByteArray;
  Off: Integer): Integer;
begin
  Result := Integer(Data[Off]) or
    (Integer(Data[Off + 1]) shl 8);
end;

function ReadI16LE(const Data: TByteArray;
  Off: Integer): Int64;
var
  V: Integer;
begin
  V := ReadU16LE(Data, Off);
  { the sign lies in the highest of 16 bits }
  if V >= 32768 then
    V := V - 65536;
  Result := V;
end;

function ReadI32LE(const Data: TByteArray;
  Off: Integer): Int64;
var
  U: UInt32;
begin
  { the lowest byte first }
  U := UInt32(Data[Off]) or
    (UInt32(Data[Off + 1]) shl 8) or
    (UInt32(Data[Off + 2]) shl 16) or
    (UInt32(Data[Off + 3]) shl 24);
  Result := Int64(Int32(U));
end;

function ExtractCString(const Data: TByteArray;
  Base, Off: Integer): string;
var
  I: Integer;
begin
  Result := '';
  I := Base + Off;
  { the text ends at a zero byte }
  while (I < System.Length(Data)) and (Data[I] <> 0) do
  begin
    Result := Result + Chr(Data[I]);
    Inc(I);
  end;
end;

constructor TTerminfo.Create;
begin
  inherited Create;
  FNames := '';
  FBools := nil;
  FNums := nil;
  FStrVals := nil;
  FStrPresent := nil;
  FExtBoolNames := nil;
  FExtBoolVals := nil;
  FExtNumNames := nil;
  FExtNumVals := nil;
  FExtStrNames := nil;
  FExtStrVals := nil;
  FExtStrPresent := nil;
end;

procedure TTerminfo.Parse(const Data: TByteArray);
var
  Magic, NameSize, BoolCount, NumCount, StrCount,
  StrTableSize, Pos2, I, Wide, NumSize, StrBase,
  ExtBoolCount, ExtNumCount, ExtStrCount, ExtOffCount,
  ExtTableSize, ExtBoolBase, ExtNumBase, ExtStrBase,
  ExtTableBase, NamesBase, Off: Integer;
  RawNames: string;
  P: Integer;
  function ReadName: string;
  var
    S: string;
  begin
    S := '';
    while (P < System.Length(Data)) and (Data[P] <> 0) do
    begin
      S := S + Chr(Data[P]);
      Inc(P);
    end;
    { step over the zero byte }
    Inc(P);
    Result := S;
  end;
begin
  if System.Length(Data) < 12 then
    raise ECursesError.Create('invalid terminfo data');
  Magic := ReadU16LE(Data, 0);
  { octal 432 is the old format, 542 the one with 32-bit numbers }
  if (Magic <> 282) and (Magic <> 542) then
    raise ECursesError.Create(
      'invalid terminfo magic number');
  Wide := Ord(Magic = 542);
  { the header: sizes of the sections that follow }
  NameSize := ReadU16LE(Data, 2);
  BoolCount := ReadU16LE(Data, 4);
  NumCount := ReadU16LE(Data, 6);
  StrCount := ReadU16LE(Data, 8);
  StrTableSize := ReadU16LE(Data, 10);
  if 12 + NameSize + BoolCount > System.Length(Data) then
    raise ECursesError.Create('truncated terminfo data');
  RawNames := '';
  for I := 0 to NameSize - 1 do
  begin
    { the names end with a zero byte }
    if Data[12 + I] = 0 then
      Break;
    RawNames := RawNames + Chr(Data[12 + I]);
  end;
  FNames := RawNames;
  Pos2 := 12 + NameSize;
  SetLength(FBools, BoolCount);
  for I := 0 to BoolCount - 1 do
    FBools[I] := Data[Pos2 + I];
  Pos2 := Pos2 + BoolCount;
  { numbers begin at an even place }
  if (Pos2 mod 2) <> 0 then
    Inc(Pos2);
  if Wide <> 0 then
    NumSize := 4
  else
    NumSize := 2;
  if Pos2 + NumCount * NumSize + StrCount * 2 >
    System.Length(Data) then
    raise ECursesError.Create('truncated terminfo data');
  SetLength(FNums, NumCount);
  for I := 0 to NumCount - 1 do
    if Wide <> 0 then
      FNums[I] := ReadI32LE(Data, Pos2 + I * 4)
    else
      FNums[I] := ReadI16LE(Data, Pos2 + I * 2);
  Pos2 := Pos2 + NumCount * NumSize;
  { the table of texts follows the offsets into it }
  StrBase := Pos2 + StrCount * 2;
  SetLength(FStrVals, StrCount);
  SetLength(FStrPresent, StrCount);
  for I := 0 to StrCount - 1 do
  begin
    Off := Integer(ReadI16LE(Data, Pos2 + I * 2));
    { a negative offset: absent or cancelled }
    if Off >= 0 then
    begin
      FStrPresent[I] := True;
      FStrVals[I] := ExtractCString(Data, StrBase, Off);
    end
    else
    begin
      FStrPresent[I] := False;
      FStrVals[I] := '';
    end;
  end;
  Pos2 := StrBase + StrTableSize;
  FExtBoolNames := nil;
  FExtBoolVals := nil;
  FExtNumNames := nil;
  FExtNumVals := nil;
  FExtStrNames := nil;
  FExtStrVals := nil;
  FExtStrPresent := nil;
  { the extended section of ncurses is not always there }
  if Pos2 + 10 > System.Length(Data) then
    Exit;
  ExtBoolCount := ReadU16LE(Data, Pos2);
  ExtNumCount := ReadU16LE(Data, Pos2 + 2);
  ExtStrCount := ReadU16LE(Data, Pos2 + 4);
  ExtOffCount := ReadU16LE(Data, Pos2 + 6);
  ExtTableSize := ReadU16LE(Data, Pos2 + 8);
  ExtBoolBase := Pos2 + 10;
  { its parts follow one another in the same order as above }
  Pos2 := ExtBoolBase + ExtBoolCount;
  if (Pos2 mod 2) <> 0 then
    Inc(Pos2);
  ExtNumBase := Pos2;
  Pos2 := Pos2 + ExtNumCount * NumSize;
  ExtStrBase := Pos2;
  Pos2 := Pos2 + ExtOffCount * 2;
  ExtTableBase := Pos2;
  Pos2 := Pos2 + ExtTableSize;
  { a damaged extension is ignored, the standard part stays }
  if ExtBoolBase + ExtBoolCount > System.Length(Data) then
    Exit;
  SetLength(FExtBoolVals, ExtBoolCount);
  for I := 0 to ExtBoolCount - 1 do
    FExtBoolVals[I] := Data[ExtBoolBase + I];
  SetLength(FExtNumVals, ExtNumCount);
  for I := 0 to ExtNumCount - 1 do
    if Wide <> 0 then
      FExtNumVals[I] := ReadI32LE(Data, ExtNumBase + I * 4)
    else
      FExtNumVals[I] := ReadI16LE(Data, ExtNumBase + I * 2);
  SetLength(FExtStrVals, ExtOffCount);
  SetLength(FExtStrPresent, ExtOffCount);
  for I := 0 to ExtOffCount - 1 do
  begin
    Off := Integer(ReadI16LE(Data, ExtStrBase + I * 2));
    if Off >= 0 then
    begin
      FExtStrPresent[I] := True;
      FExtStrVals[I] := ExtractCString(Data, ExtTableBase, Off);
    end
    else
    begin
      FExtStrPresent[I] := False;
      FExtStrVals[I] := '';
    end;
  end;
  { the names come after the texts, for all three kinds }
  NamesBase := Pos2;
  P := NamesBase;
  SetLength(FExtBoolNames, ExtBoolCount);
  for I := 0 to ExtBoolCount - 1 do
    FExtBoolNames[I] := ReadName;
  SetLength(FExtNumNames, ExtNumCount);
  for I := 0 to ExtNumCount - 1 do
    FExtNumNames[I] := ReadName;
  SetLength(FExtStrNames, ExtStrCount);
  for I := 0 to ExtStrCount - 1 do
    FExtStrNames[I] := ReadName;
end;

function IndexInTable(const Table: TStringArray;
  Count: Integer; const Cap: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to Count - 1 do
    { the place in the table is the place in the file }
    if Table[I] = Cap then
      Exit(I);
end;

function LookupCode(const Cap: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to CapAliasCount - 1 do
    { from the short name to the long one that the tables use }
    if CapAliasCodes[I] = Cap then
      Exit(CapAliasNames[I]);
end;

function TTerminfo.FindStd(const Cap: string;
  Section: Integer): Integer;
var
  Canonical: string;
begin
  Canonical := LookupCode(Cap);
  { unknown there, so it can only be an extended one }
  if Canonical = '' then
    Exit(-1);
  case Section of
    0: Result := IndexInTable(
      BooleanNames, BooleanNamesCount, Canonical);
    1: Result := IndexInTable(
      NumberNames, NumberNamesCount, Canonical);
  else
    Result := IndexInTable(
      StringNames, StringNamesCount, Canonical);
  end;
end;

function TTerminfo.FindExt(const Cap: string;
  Section: Integer): Integer;
begin
  case Section of
    0: Result := IndexInTable(FExtBoolNames,
      System.Length(FExtBoolNames), Cap);
    1: Result := IndexInTable(FExtNumNames,
      System.Length(FExtNumNames), Cap);
  else
    Result := IndexInTable(FExtStrNames,
      System.Length(FExtStrNames), Cap);
  end;
end;

function TTerminfo.TigetStr(const Cap: string;
  out Value: string): Boolean;
var
  Idx: Integer;
begin
  Value := '';
  Idx := FindStd(Cap, 2);
  if Idx >= 0 then
  begin
    { older entries may hold fewer strings than the table }
    if (Idx < System.Length(FStrPresent)) and
      FStrPresent[Idx] then
    begin
      Value := FStrVals[Idx];
      Exit(True);
    end;
    Exit(False);
  end;
  Idx := FindExt(Cap, 2);
  if (Idx >= 0) and (Idx < System.Length(FExtStrPresent)) and
    FExtStrPresent[Idx] then
  begin
    Value := FExtStrVals[Idx];
    Exit(True);
  end;
  Result := False;
end;

function TTerminfo.TigetNum(const Cap: string): Int64;
var
  Idx: Integer;
begin
  Idx := FindStd(Cap, 1);
  if Idx >= 0 then
  begin
    { -2 is what tigetnum() gives for something that is no number }
    if Idx < System.Length(FNums) then
      Exit(FNums[Idx]);
    Exit(-2);
  end;
  Idx := FindExt(Cap, 1);
  if Idx >= 0 then
    Exit(FExtNumVals[Idx]);
  Result := -2;
end;

function TTerminfo.TigetFlag(const Cap: string): Integer;
var
  Idx: Integer;
begin
  Idx := FindStd(Cap, 0);
  if Idx >= 0 then
  begin
    { -1 is what tigetflag() gives for something that is no flag }
    if Idx < System.Length(FBools) then
      Exit(Integer(FBools[Idx]));
    Exit(-1);
  end;
  Idx := FindExt(Cap, 0);
  if Idx >= 0 then
    Exit(Integer(FExtBoolVals[Idx]));
  Result := -1;
end;

function SetupTermFromBytes(
  const Data: TByteArray): TTerminfo;
begin
  Result := TTerminfo.Create;
  try
    Result.Parse(Data);
  except
    { do not leak the object when the data is bad }
    Result.Free;
    raise;
  end;
end;

{ ---- tparm engine ---- }

type
  TParmCell = record
    IsStr: Boolean;
    I: Int64;
    S: string;
  end;
  TParmFrame = record
    ParentActive: Boolean;
    CondTrue: Boolean;
    Phase: Integer;  { 0 evaluating, 1 then-branch, 2 else-branch }
  end;

function ParseParmInt(const S: string): Int64;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  Acc: UInt64;
begin
  Result := 0;
  T := S;
  I := 1;
  Neg := False;
  { white space, sign, digits; anything behind them is ignored }
  while (I <= System.Length(T)) and (T[I] = ' ') do
    Inc(I);
  if (I <= System.Length(T)) and
    ((T[I] = '-') or (T[I] = '+')) then
  begin
    Neg := T[I] = '-';
    Inc(I);
  end;
  Acc := 0;
  while (I <= System.Length(T)) and
    (T[I] >= '0') and (T[I] <= '9') do
  begin
    Acc := Acc * 10 + UInt64(Ord(T[I]) - 48);
    Inc(I);
  end;
  if Neg then
    Result := -Int64(Acc)
  else
    Result := Int64(Acc);
end;

function FormatDecimalW(V: Int64; Width: Integer;
  ZeroPad: Boolean): string;
var
  Digits, Sign: string;
  AV: UInt64;
  Pad: Integer;
begin
  if V < 0 then
  begin
    Sign := '-';
    { the largest negative number keeps its value as unsigned }
    AV := UInt64(-V);
  end
  else
  begin
    Sign := '';
    AV := UInt64(V);
  end;
  Digits := '';
  if AV = 0 then
    Digits := '0'
  else
    while AV > 0 do
    begin
      Digits := Chr(48 + Integer(AV mod 10)) + Digits;
      AV := AV div 10;
    end;
  { the sign counts for the width }
  Pad := Width - (System.Length(Sign) + System.Length(Digits));
  Result := Sign;
  while Pad > 0 do
  begin
    { zeros go between the sign and the digits }
    if ZeroPad then
      Result := Result + '0'
    else
      Result := Result + ' ';
    Dec(Pad);
  end;
  Result := Result + Digits;
end;

function FormatBaseW(V: Int64; Width: Integer;
  ZeroPad: Boolean; Base: Integer;
  Upper: Boolean): string;
const
  HD: string = '0123456789abcdef';
  HU: string = '0123456789ABCDEF';
var
  Digits: string;
  AV: UInt64;
  Pad: Integer;
begin
  { a negative number shows its bits, as with printf }
  AV := UInt64(V);
  Digits := '';
  if AV = 0 then
    Digits := '0'
  else
    while AV > 0 do
    begin
      if Upper then
        Digits := HU[Integer(AV mod UInt64(Base)) + 1] + Digits
      else
        Digits := HD[Integer(AV mod UInt64(Base)) + 1] + Digits;
      AV := AV div UInt64(Base);
    end;
  Pad := Width - System.Length(Digits);
  Result := '';
  while Pad > 0 do
  begin
    if ZeroPad then
      Result := Result + '0'
    else
      Result := Result + ' ';
    Dec(Pad);
  end;
  Result := Result + Digits;
end;

function TParm(const Fmt: string;
  const Params: TStringArray): string;
var
  Cells: array of TParmCell;
  Vars: array[0..51] of TParmCell;
  Stack: array of TParmCell;
  Frames: array of TParmFrame;
  Out2: string;
  I, N, Width, VI: Integer;
  ZeroPad, Active: Boolean;
  C, D: Char;
  V, A2, B2: Int64;
  DigitsW: string;
  function CurActive: Boolean;
  var
    F: TParmFrame;
  begin
    { outside of all conditions }
    if System.Length(Frames) = 0 then
      Exit(True);
    F := Frames[High(Frames)];
    { nothing is active within a branch that is not taken }
    if not F.ParentActive then
      Exit(False);
    { the condition itself is always worked out }
    case F.Phase of
      0: Result := True;
      1: Result := F.CondTrue;
    else
      Result := not F.CondTrue;
    end;
  end;
  procedure PushCell(const Cell: TParmCell);
  var
    M: Integer;
  begin
    M := System.Length(Stack);
    SetLength(Stack, M + 1);
    Stack[M] := Cell;
  end;
  procedure PushInt(X: Int64);
  var
    Cell: TParmCell;
  begin
    Cell.IsStr := False;
    Cell.I := X;
    Cell.S := '';
    PushCell(Cell);
  end;
  function PopCell: TParmCell;
  var
    M: Integer;
  begin
    M := System.Length(Stack);
    { an empty stack gives 0, as in ncurses }
    if M = 0 then
    begin
      Result.IsStr := False;
      Result.I := 0;
      Result.S := '';
      Exit;
    end;
    Result := Stack[M - 1];
    SetLength(Stack, M - 1);
  end;
  function PopInt: Int64;
  var
    Cell: TParmCell;
  begin
    Cell := PopCell;
    { a text is read as a number if one is needed }
    if Cell.IsStr then
      Result := ParseParmInt(Cell.S)
    else
      Result := Cell.I;
  end;
  function PopStr: string;
  var
    Cell: TParmCell;
  begin
    Cell := PopCell;
    if Cell.IsStr then
      Result := Cell.S
    else
      Result := IntToStr(Cell.I);
  end;
begin
  { each parameter is kept as text and as number }
  SetLength(Cells, System.Length(Params));
  for I := 0 to High(Params) do
  begin
    Cells[I].IsStr := True;
    Cells[I].S := Params[I];
    Cells[I].I := ParseParmInt(Params[I]);
  end;
  { the variables a to z and A to Z }
  for I := 0 to 51 do
  begin
    Vars[I].IsStr := False;
    Vars[I].I := 0;
    Vars[I].S := '';
  end;
  Stack := nil;
  { the parameters lie on the stack, for formats without %p }
  for I := High(Params) downto 0 do
    PushCell(Cells[I]);
  Frames := nil;
  Out2 := '';
  I := 1;
  N := System.Length(Fmt);
  while I <= N do
  begin
    C := Fmt[I];
    if C <> '%' then
    begin
      { plain text only in a branch that is taken }
      if CurActive then
        Out2 := Out2 + C;
      Inc(I);
      Continue;
    end;
    Inc(I);
    { a single percent sign at the end }
    if I > N then
    begin
      if CurActive then
        Out2 := Out2 + '%';
      Break;
    end;
    D := Fmt[I];
    Active := CurActive;
    if D = '%' then
    begin
      if Active then
        Out2 := Out2 + '%';
      Inc(I);
    end
    else if D = 'p' then
    begin
      Inc(I);
      if I <= N then
      begin
        { "1" is parameter 0 }
        VI := Ord(Fmt[I]) - 49;
        if Active and (VI >= 0) and (VI <= 8) then
        begin
          if VI < System.Length(Cells) then
            PushCell(Cells[VI])
          else
            PushInt(0);
        end;
        Inc(I);
      end;
    end
    { %i: rows and columns count from 1 in the terminal }
    else if D = 'i' then
    begin
      if Active then
      begin
        if System.Length(Cells) > 0 then
        begin
          Inc(Cells[0].I);
          Cells[0].S := IntToStr(Cells[0].I);
        end;
        { only the first two parameters }
        if System.Length(Cells) > 1 then
        begin
          Inc(Cells[1].I);
          Cells[1].S := IntToStr(Cells[1].I);
        end;
      end;
      Inc(I);
    end
    else if D = 'P' then
    begin
      Inc(I);
      if I <= N then
      begin
        { a to z come first, then A to Z }
        VI := Ord(Fmt[I]);
        if VI >= 97 then
          VI := VI - 97
        else
          VI := VI - 65 + 26;
        if Active and (VI >= 0) and (VI <= 51) then
          Vars[VI] := PopCell;
        Inc(I);
      end;
    end
    else if D = 'g' then
    begin
      Inc(I);
      if I <= N then
      begin
        { a to z come first, then A to Z }
        VI := Ord(Fmt[I]);
        if VI >= 97 then
          VI := VI - 97
        else
          VI := VI - 65 + 26;
        if Active and (VI >= 0) and (VI <= 51) then
          PushCell(Vars[VI]);
        Inc(I);
      end;
    end
    { %'c' puts a character on the stack as a number }
    else if D = '''' then
    begin
      Inc(I);
      if I <= N then
      begin
        if Active then
          PushInt(Byte(Fmt[I]));
        Inc(I);
        if (I <= N) and (Fmt[I] = '''') then
          Inc(I);
      end;
    end
    { a number in curly brackets goes onto the stack }
    else if D = '{' then
    begin
      V := 0;
      Inc(I);
      while (I <= N) and (Fmt[I] >= '0') and
        (Fmt[I] <= '9') do
      begin
        V := V * 10 + (Ord(Fmt[I]) - 48);
        Inc(I);
      end;
      if (I <= N) and (Fmt[I] = '}') then
        Inc(I);
      if Active then
        PushInt(V);
    end
    { %? begins a condition }
    else if D = '?' then
    begin
      SetLength(Frames, System.Length(Frames) + 1);
      Frames[High(Frames)].ParentActive := Active;
      Frames[High(Frames)].CondTrue := False;
      Frames[High(Frames)].Phase := 0;
      Inc(I);
    end
    { %t ends the test }
    else if D = 't' then
    begin
      { in %? a %t A %e b %t B %; the test b does not count once a was true:
        then nothing is active up to the end }
      if Active and (System.Length(Frames) > 0) then
      begin
        Frames[High(Frames)].CondTrue := PopInt <> 0;
        Frames[High(Frames)].Phase := 1;
      end;
      Inc(I);
    end
    { %e begins the other branch }
    else if D = 'e' then
    begin
      if System.Length(Frames) > 0 then
        Frames[High(Frames)].Phase := 2;
      Inc(I);
    end
    { %; ends the condition }
    else if D = ';' then
    begin
      if System.Length(Frames) > 0 then
        SetLength(Frames, System.Length(Frames) - 1);
      Inc(I);
    end
    else if Active and ((D = '+') or (D = '-') or
      (D = '*') or (D = '/') or (D = 'm') or
      (D = '&') or (D = '|') or (D = '^') or
      (D = '=') or (D = '<') or (D = '>') or
      (D = 'A') or (D = 'O')) then
    begin
      { the second operand lies on top }
      B2 := PopInt;
      A2 := PopInt;
      case D of
        '+': V := A2 + B2;
        '-': V := A2 - B2;
        '*': V := A2 * B2;
        { a division by 0 gives 0, as in ncurses }
        '/': if B2 <> 0 then V := A2 div B2 else V := 0;
        'm': if B2 <> 0 then V := A2 mod B2 else V := 0;
        '&': V := A2 and B2;
        '|': V := A2 or B2;
        '^': V := A2 xor B2;
        '=': V := Ord(A2 = B2);
        '<': V := Ord(A2 < B2);
        '>': V := Ord(A2 > B2);
        'A': V := Ord((A2 <> 0) and (B2 <> 0));
        'O': V := Ord((A2 <> 0) or (B2 <> 0));
      else
        V := 0;
      end;
      PushInt(V);
      Inc(I);
    end
    else if Active and (D = '~') then
    begin
      PushInt(not PopInt);
      Inc(I);
    end
    else if Active and (D = '!') then
    begin
      PushInt(Ord(PopInt = 0));
      Inc(I);
    end
    { the length of a text; the tparm() of Python takes only numbers }
    else if D = 'l' then
    begin
      if Active then
        raise ECursesError.Create(
          'tparm() returned NULL');
      Inc(I);
    end
    else if (D = 'd') or (D = 'o') or
      (D = 'x') or (D = 'X') or (D = 'c') or (D = 's') or
      (D = '0') or ((D >= '1') and (D <= '9')) then
    begin
      ZeroPad := False;
      Width := 0;
      { a width in front of the letter }
      if (D >= '0') and (D <= '9') then
      begin
        DigitsW := '';
        while (I <= N) and (Fmt[I] >= '0') and
          (Fmt[I] <= '9') do
        begin
          DigitsW := DigitsW + Fmt[I];
          Inc(I);
        end;
        { a zero in front asks for zeros }
        if (System.Length(DigitsW) > 1) and
          (DigitsW[1] = '0') then
          ZeroPad := True;
        Width := Integer(ParseParmInt(DigitsW));
        if I <= N then
          D := Fmt[I]
        else
          D := #0;
      end;
      { the directive is read in any case, but written only when active }
      if Active then
      begin
        { the letter tells the kind of output }
        case D of
          'd':
            Out2 := Out2 + FormatDecimalW(PopInt, Width,
              ZeroPad);
          'o':
            Out2 := Out2 + FormatBaseW(PopInt, Width,
              ZeroPad, 8, False);
          'x':
            Out2 := Out2 + FormatBaseW(PopInt, Width,
              ZeroPad, 16, False);
          'X':
            Out2 := Out2 + FormatBaseW(PopInt, Width,
              ZeroPad, 16, True);
          'c':
            Out2 := Out2 + Chr(PopInt and 255);
          's':
            Out2 := Out2 + PopStr;
        else
          ;
        end;
      end;
      Inc(I);
    end
    { an unknown directive is skipped }
    else
    begin
      Inc(I);
    end;
  end;
  Result := Out2;
end;

end.
