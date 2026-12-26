unit LisaLook;

{ LisaLook - the look of the Apple Lisa's Office System for programs that use
  the unit Tkinter, sharp on the screens of today.

  Original work of this project, not a port. It has no fonts, icons or code
  of Apple: every shape is computed here for the size of a pixel, and the
  text is in a plain font of the computer.

  It is a homage to the Lisa, which showed in 1983 that Pascal is a language
  for graphical programs. The applications of the Office System were written
  mainly in Clascal, Apple's Pascal with classes. From Clascal came Object
  Pascal, which Larry Tesler's team at Apple designed with the advice of
  Niklaus Wirth, and Object Pascal is what Free Pascal compiles today.
  (computerhistory.org/blog/the-lisa-apples-most-influential-failure,
  en.wikipedia.org/wiki/Clascal, en.wikipedia.org/wiki/Object_Pascal)

    Root := TTk.Create;
    UseLisaLook(Root);       before the widgets are made

  After that call:
  - The themed widgets of the unit TkTtk are black on white with thin
    outlines: round buttons, a thick ring for the default button, square and
    round check marks, scroll bars with a gray dither, arrows and an
    elevator, black selections.
  - The classic widgets of Tkinter get the same colors, lines and font. Tk
    gives them no round corners, so prefer the themed ones.

  The style Plain.Treeview is a table without an outline, to fill a window,
  and Title.TMenubutton the title of a menu in a menu bar.

  A Lisa showed all windows on one gray desktop. TLisaDesktop is such a
  desktop within one window of the system, with a menu bar at the top, and
  TLisaWindow a window on it, with a black title bar while it is active.
  Its scroll bars turn white when another window becomes active.

    Desktop := TLisaDesktop.Create(Root);
    Desktop.Pack(['fill', 'both', 'expand', True]);
    FileMenu := Desktop.AddMenu('File/Print');
    FileMenu.AddCommand(['label', 'Quit', 'command', @Root.Quit]);
    Window := TLisaWindow.Create(Desktop, 'Letter', 40, 30, 400, 250);
    TkTtk.TLabel.Create(Window.Body, ['text', 'Hello']).Pack;

  The title bar and the menus of a normal window (TTk, TToplevel) are those
  of the system. On macOS so are the opened menus of the desktop and the
  classic buttons, which Tk leaves to macOS to draw.

  Scale is the number of screen pixels for one line of the Lisa. 0 takes it
  from the resolution that Tk reports: 1 up to about 140 dots per inch, 2
  above, and so on. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Classes, Tkinter;

const
  { The name of the ttk theme is this with the scale: lisa1, lisa2 }
  LISA_THEME = 'lisa';

type
  TLisaWindow = class;

  { the gray desktop with a menu bar }
  TLisaDesktop = class(Tkinter.TFrame)
  private
    FMenuBar: Tkinter.TFrame;
    FSurface: Tkinter.TLabel;
    FPattern: TPhotoImage;
    FWindows: TFPList;
    FActive: TLisaWindow;
    FCascade: Integer;
    FPressedId, FMappedId: string;
    procedure SurfaceSized(Event: TTkEvent);
    procedure Pressed(Event: TTkEvent);
    procedure TitlePressed(Event: TTkEvent);
    procedure ScrollbarMapped(Event: TTkEvent);
    function WindowOf(W: TMisc): TLisaWindow;
    procedure SetActive(Window: TLisaWindow);
  protected
    procedure CloseWindow; override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    destructor Destroy; override;
    { a new menu at the right of the others }
    function AddMenu(const Title: string): TMenu;
    property MenuBar: Tkinter.TFrame read FMenuBar;
    { the gray part, the master of the windows }
    property Surface: Tkinter.TLabel read FSurface;
    { the window with the black title; nil: none }
    property Active: TLisaWindow read FActive write SetActive;
  end;

  { a window on the desktop }
  TLisaWindow = class(Tkinter.TFrame)
  private
    FDesktop: TLisaDesktop;
    FTitleBar, FIcon: Tkinter.TLabel;
    FBody: Tkinter.TFrame;
    FGrowBox: Tkinter.TLabel;
    FOnClose: TTkCommandMethod;
    FGrabX, FGrabY, FMinWidth, FMinHeight: Integer;
    procedure MovePressed(Event: TTkEvent);
    procedure Moved(Event: TTkEvent);
    procedure GrowPressed(Event: TTkEvent);
    procedure Grown(Event: TTkEvent);
    procedure IconOpened(Event: TTkEvent);
    procedure ShowActive(Active: Boolean);
    function GetTitle: string;
    procedure SetTitle(const S: string);
  protected
    procedure CloseWindow; override;
  public
    { The place and the size are in lines of the Lisa, so that a window
      looks alike at each scale. Width and Height below 1: as large as the
      contents ask. }
    constructor Create(ADesktop: TLisaDesktop; const ATitle: string;
      X: Integer = -1; Y: Integer = -1; AWidth: Integer = 0;
      AHeight: Integer = 0);
    { brings the window to the front and makes its title black }
    procedure Activate;
    { calls OnClose; without it, DestroyWidget }
    procedure Close; virtual;
    { a box at the lower right corner that changes the size }
    procedure AddGrowBox;
    { the frame for the contents }
    property Body: Tkinter.TFrame read FBody;
    property Desktop: TLisaDesktop read FDesktop;
    property Title: string read GetTitle write SetTitle;
    { the user has opened the icon in the title bar }
    property OnClose: TTkCommandMethod read FOnClose write FOnClose;
  end;

{ gives an interpreter the look; again with another Scale changes it }
procedure UseLisaLook(Root: TMisc; Scale: Integer = 0);
{ the pixels for one line; 0 before UseLisaLook }
function LisaScale(W: TMisc): Integer;
{ the family of the font that the look uses }
function LisaFontFamily(W: TMisc): string;

implementation

uses
  SysUtils, Math, PyTypes, TkTtk;

const
  Prefix = 'lisalook.';
  { sizes, in lines of the Lisa }
  BarSize = 16;
  CheckSize = 13;
  ButtonRadius = 7;
  { gray of the text of a widget that is off }
  OffColor = '#8c8c8c';

type
  { opens the protected methods of TMisc }
  TOpenMisc = class(TMisc);

  { a picture in shades from 0 (white) to 1 (black). Coordinates are in
    lines, X and Y to the right and down. }
  TDrawing = class
  private
    FScale, FWidth, FHeight: Integer;
    FDark: array of Double;
    procedure Blend(X, Y: Integer; Cover, Shade: Double);
  public
    constructor Create(AScale: Integer; AWidth, AHeight: Double);
    procedure RoundRect(X0, Y0, X1, Y1, Radius, Shade: Double);
    { an outline and its inside }
    procedure Box(X0, Y0, X1, Y1, Radius, Line, Inside: Double);
    procedure Polygon(const Points: array of Double; Shade: Double);
    { each second dot black }
    procedure Dither(X0, Y0, X1, Y1: Integer);
    { makes or changes an image of Tk; the result is its name }
    function Save(Tk: TTkApp; const Name: string): string;
    property Width: Integer read FWidth;
    property Height: Integer read FHeight;
  end;

{ the name of an image of Tk }
function ImageName(Scale: Integer; const Name: string): string;
begin
  { the scale is in the name, for pictures of several scales can be there at
    once }
  Result := Prefix + IntToStr(Scale) + '.' + Name;
end;

{ ---- TDrawing ---- }

constructor TDrawing.Create(AScale: Integer; AWidth, AHeight: Double);
begin
  inherited Create;
  FScale := AScale;
  { the size in pixels }
  FWidth := Round(AWidth * AScale);
  FHeight := Round(AHeight * AScale);
  SetLength(FDark, FWidth * FHeight);
end;

procedure TDrawing.Blend(X, Y: Integer; Cover, Shade: Double);
var
  P: Integer;
begin
  { row after row }
  P := Y * FWidth + X;
  { the old shade shows through where the new one covers only a part }
  FDark[P] := FDark[P] * (1 - Cover) + Shade * Cover;
end;

procedure TDrawing.RoundRect(X0, Y0, X1, Y1, Radius, Shade: Double);
var
  X, Y: Integer;
  MidX, MidY, HalfW, HalfH, DX, DY, Dist: Double;
begin
  { lines of the Lisa become pixels }
  X0 := X0 * FScale;
  Y0 := Y0 * FScale;
  X1 := X1 * FScale;
  Y1 := Y1 * FScale;
  Radius := Max(Radius * FScale, 0);
  { the middle and half the size, without the round corners }
  MidX := (X0 + X1) / 2;
  MidY := (Y0 + Y1) / 2;
  HalfW := (X1 - X0) / 2 - Radius;
  HalfH := (Y1 - Y0) / 2 - Radius;
  { only the pixels that the shape can touch, and none outside of the picture
    }
  for Y := Max(0, Floor(Y0)) to Min(FHeight, Ceil(Y1)) - 1 do
    for X := Max(0, Floor(X0)) to Min(FWidth, Ceil(X1)) - 1 do
    begin
      { the distance of the middle of the pixel from the edge }
      DX := Abs(X + 0.5 - MidX) - HalfW;
      DY := Abs(Y + 0.5 - MidY) - HalfH;
      { near a corner the distance to its circle counts, else that to the
        straight side }
      if (DX > 0) and (DY > 0) then
        Dist := Sqrt(DX * DX + DY * DY) - Radius
      else
        Dist := Max(DX, DY) - Radius;
      { a pixel on the edge is covered in part, which makes the edge smooth }
      if Dist < 0.5 then
        Blend(X, Y, Min(1, 0.5 - Dist), Shade);
    end;
end;

procedure TDrawing.Box(X0, Y0, X1, Y1, Radius, Line, Inside: Double);
begin
  { a black shape, and a smaller one on it that leaves the line free }
  RoundRect(X0, Y0, X1, Y1, Radius, 1);
  RoundRect(X0 + Line, Y0 + Line, X1 - Line, Y1 - Line, Radius - Line,
    Inside);
end;

procedure TDrawing.Polygon(const Points: array of Double; Shade: Double);
const
  Fine = 4;
var
  X, Y, SX, SY, N, M, Hits: Integer;
  PX, PY, AX, AY, BX, BY: Double;
  Inside: Boolean;
begin
  for Y := 0 to FHeight - 1 do
    for X := 0 to FWidth - 1 do
    begin
      { 16 points in each pixel; how many are inside gives the cover }
      Hits := 0;
      for SY := 0 to Fine - 1 do
        for SX := 0 to Fine - 1 do
        begin
          PX := (X + (SX + 0.5) / Fine) / FScale;
          PY := (Y + (SY + 0.5) / Fine) / FScale;
          Inside := False;
          { M is the corner before N; the last one comes before the first }
          M := Length(Points) div 2 - 1;
          for N := 0 to Length(Points) div 2 - 1 do
          begin
            AX := Points[2 * N];
            AY := Points[2 * N + 1];
            BX := Points[2 * M];
            BY := Points[2 * M + 1];
            { the side crosses the height of the point, and to the right of
              it: each time it changes between inside and outside }
            if ((AY > PY) <> (BY > PY)) and
              (PX < (BX - AX) * (PY - AY) / (BY - AY) + AX) then
              Inside := not Inside;
            M := N;
          end;
          if Inside then
            Inc(Hits);
        end;
      if Hits > 0 then
        Blend(X, Y, Hits / (Fine * Fine), Shade);
    end;
end;

procedure TDrawing.Dither(X0, Y0, X1, Y1: Integer);
var
  X, Y: Integer;
begin
  for Y := Y0 * FScale to Y1 * FScale - 1 do
    for X := X0 * FScale to X1 * FScale - 1 do
      { a chessboard, each square one line wide and high }
      Blend(X, Y, 1, Ord(not Odd(X div FScale + Y div FScale)));
end;

function TDrawing.Save(Tk: TTkApp; const Name: string): string;
var
  X, Y, Light: Integer;
  Data, Shade: string;
begin
  Result := ImageName(FScale, Name);
  Data := '';
  for Y := 0 to FHeight - 1 do
  { rows in braces, the colours separated by blanks, as Tk takes them }
  begin
    Data := Data + '{';
    for X := 0 to FWidth - 1 do
    begin
      { Tk wants brightness, the drawing has darkness }
      Light := EnsureRange(Round(255 * (1 - FDark[Y * FWidth + X])), 0,
        255);
      Shade := LowerCase(HexStr(Light, 2));
      Data := Data + '#' + Shade + Shade + Shade + ' ';
    end;
    Data := Data + '} ';
  end;
  { an image that exists already is made new under the same name }
  Tk.Call(['image', 'create', 'photo', Result, '-width', FWidth, '-height',
    FHeight]);
  Tk.Call([Result, 'put', Data]);
end;

{ ---- The pictures ---- }

{ These functions draw one picture each and give its name. S is the scale. }

function DrawButton(Tk: TTkApp; S: Integer; const Name: string;
  Ring, Down: Boolean): string;
var
  D: TDrawing;
begin
  { an empty margin for the ring, so that all buttons are aligned }
  D := TDrawing.Create(S, 28, 28);
  { the thick ring around the button that Return presses }
  if Ring then
    D.Box(0, 0, 28, 28, ButtonRadius + 3, 2, 0);
  { black inside while it is pressed }
  D.Box(3, 3, 25, 25, ButtonRadius, 1, Ord(Down));
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ Mark 0: empty, 1: marked, 2: neither }
function DrawCheck(Tk: TTkApp; S: Integer; const Name: string;
  Radius: Double; Mark: Integer; Down, Off: Boolean): string;
var
  D: TDrawing;
  Ink: Double;
begin
  Ink := 1;
  { gray when it cannot be used }
  if Off then
    Ink := 0.45;
  { the space at the right is the distance to the text }
  D := TDrawing.Create(S, CheckSize + 5, CheckSize);
  D.RoundRect(0, 0, CheckSize, CheckSize, Radius, Ink);
  { a thicker line while the mouse button is down }
  if Down then
    D.RoundRect(2, 2, CheckSize - 2, CheckSize - 2, Radius - 2, 0)
  else
    D.RoundRect(1, 1, CheckSize - 1, CheckSize - 1, Radius - 1, 0);
  { the mark is a filled shape, or a bar for "neither" }
  if Mark = 1 then
    D.RoundRect(3, 3, CheckSize - 3, CheckSize - 3, Radius - 3, Ink)
  else if Mark = 2 then
    D.RoundRect(3, 6, CheckSize - 3, CheckSize - 6, 0, Ink);
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ Side: u, d, l or r. A hollow arrow with a tail, black while pressed }
function DrawArrow(Tk: TTkApp; S: Integer; const Name: string; Side: Char;
  Down, Off, Boxed: Boolean): string;
const
  Outer: array[0..13] of Double = (8, 2.5, 13.5, 8.25, 10.75, 8.25, 10.75,
    13, 5.25, 13, 5.25, 8.25, 2.5, 8.25);
  Inner: array[0..13] of Double = (8, 4, 11, 7.25, 9.75, 7.25, 9.75, 12,
    6.25, 12, 6.25, 7.25, 5, 7.25);

  function Turned(const P: array of Double): specialize TArray<Double>;
  var
    N: Integer;
    X, Y: Double;
  begin
    Result := nil;
    SetLength(Result, Length(P));
    { turned from the arrow that points up: mirrored, or X and Y changed }
    for N := 0 to Length(P) div 2 - 1 do
    begin
      X := P[2 * N];
      Y := P[2 * N + 1];
      case Side of
        'd': Y := BarSize - Y;
        'l':
          begin
            X := P[2 * N + 1];
            Y := P[2 * N];
          end;
        'r':
          begin
            X := BarSize - P[2 * N + 1];
            Y := P[2 * N];
          end;
      end;
      Result[2 * N] := X;
      Result[2 * N + 1] := Y;
    end;
  end;

var
  D: TDrawing;
begin
  D := TDrawing.Create(S, BarSize, BarSize);
  if Boxed then
    D.Box(0, 0, BarSize, BarSize, 0, 1, 0);
  { without an arrow when there is nothing to scroll }
  if not Off then
  begin
    D.Polygon(Turned(Outer), 1);
    { the white inside; while pressed the arrow stays black }
    if not Down then
      D.Polygon(Turned(Inner), 0);
  end;
  Result := D.Save(Tk, Name);
  D.Free;
end;

type
  TFill = (flWhite, flDither, flBlack, flGray);

{ a box with straight corners }
function DrawBox(Tk: TTkApp; S: Integer; const Name: string; Size: Integer;
  Line: Double; Fill: TFill): string;
var
  D: TDrawing;
begin
  D := TDrawing.Create(S, Size, Size);
  { a black outline with the pattern inside }
  if Fill = flDither then
  begin
    D.RoundRect(0, 0, Size, Size, 0, 1);
    D.Dither(1, 1, Size - 1, Size - 1);
  end
  else if Fill = flGray then
  begin
    { a gray outline, white inside }
    D.RoundRect(0, 0, Size, Size, 0, 0.45);
    D.RoundRect(Line, Line, Size - Line, Size - Line, 0, 0);
  end
  else
    D.Box(0, 0, Size, Size, 0, Line, Ord(Fill = flBlack));
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ a triangle for the rows of a tree }
function DrawTurner(Tk: TTkApp; S: Integer; const Name: string;
  Open, Leaf, Light: Boolean): string;
var
  D: TDrawing;
begin
  D := TDrawing.Create(S, 13, 12);
  if Light then
    D.RoundRect(0, 0, 13, 12, 0, 1);
  { a leaf has no triangle, only the space of one }
  if not Leaf then
    { downwards when open, to the right when closed }
    if Open then
      D.Polygon([1.5, 3, 10.5, 3, 6, 9], Ord(not Light))
    else
      D.Polygon([3, 1.5, 9, 6, 3, 10.5], Ord(not Light));
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ a small triangle, for menu buttons and spin boxes }
function DrawMark(Tk: TTkApp; S: Integer; const Name: string; Up: Boolean;
  Ink: Double): string;
var
  D: TDrawing;
begin
  D := TDrawing.Create(S, 13, 8);
  if Up then
    D.Polygon([2, 7, 6.5, 1.5, 11, 7], Ink)
  else
    D.Polygon([2, 1, 11, 1, 6.5, 6.5], Ink);
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ the head of a column: a line below and at the right }
function DrawHeading(Tk: TTkApp; S: Integer; const Name: string;
  Down: Boolean): string;
var
  D: TDrawing;
begin
  D := TDrawing.Create(S, 8, 8);
  { black everywhere, then the inside over all but the last line and column }
  D.RoundRect(0, 0, 8, 8, 0, 1);
  D.RoundRect(0, 0, 7, 7, 0, Ord(Down));
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ the knob of a scale }
function DrawKnob(Tk: TTkApp; S: Integer; const Name: string;
  Fill: TFill): string;
var
  D: TDrawing;
begin
  D := TDrawing.Create(S, 11, 17);
  D.Box(0, 0, 11, 17, 3, 1, Ord(Fill = flBlack));
  if Fill = flGray then
    D.Box(0, 0, 11, 17, 3, 1, 0.45);
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ the groove of a scale: a black line in the middle }
function DrawGroove(Tk: TTkApp; S: Integer; const Name: string;
  Upright: Boolean): string;
var
  D: TDrawing;
begin
  if Upright then
  begin
    D := TDrawing.Create(S, 17, 9);
    { five parts in width: the white groove between two black lines }
    D.Box(6.5, 0, 10.5, 9, 0, 1, 0);
  end
  else
  begin
    D := TDrawing.Create(S, 9, 17);
    D.Box(0, 6.5, 9, 10.5, 0, 1, 0);
  end;
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ two overlapping squares }
function DrawGrow(Tk: TTkApp; S: Integer; const Name: string;
  Marked, Boxed: Boolean): string;
var
  D: TDrawing;
begin
  D := TDrawing.Create(S, BarSize, BarSize);
  if Boxed then
    D.Box(0, 0, BarSize, BarSize, 0, 1, 0);
  if Marked then
  begin
    { the large square first, the small one lies on it }
    D.Box(5, 5, 13, 13, 0, 1, 0);
    D.Box(3, 3, 9, 9, 0, 1, 0);
  end;
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ a sheet with a folded corner }
function DrawSheet(Tk: TTkApp; S: Integer; const Name: string;
  Light: Boolean): string;
var
  D: TDrawing;
  N: Integer;
begin
  D := TDrawing.Create(S, 16, 14);
  if Light then
  begin
    { on a black bar }
    D.RoundRect(0, 0, 16, 14, 0, 1);
    D.Polygon([3, 1, 10, 1, 13, 4, 13, 13, 3, 13], 0);
  end
  else
  begin
    { the sheet in black, then a smaller one in white: the outline is left }
    D.Polygon([3, 1, 10, 1, 13, 4, 13, 13, 3, 13], 1);
    D.Polygon([4, 2, 9.6, 2, 12, 4.4, 12, 12, 4, 12], 0);
  end;
  { three lines of text }
  for N := 0 to 2 do
    D.RoundRect(5, 5 + 2 * N, 11, 6 + 2 * N, 0, 1);
  Result := D.Save(Tk, Name);
  D.Free;
end;

{ ---- The theme ---- }

function LisaScale(W: TMisc): Integer;
begin
  Result := 0;
  { the scale is kept in a variable of Tk; 0 means that the look was not used
    yet }
  if W.Tk.Eval('info exists ' + Prefix + 'scale') = '1' then
    Result := W.Tk.GetInt(W.GetVar(Prefix + 'scale'));
end;

function LisaFontFamily(W: TMisc): string;
const
  Wanted: array[0..7] of string = ('Geneva', 'Helvetica', 'Nimbus Sans',
    'Liberation Sans', 'Arial', 'FreeSans', 'Inter', 'DejaVu Sans');
var
  Have: TStringArray;
  Want, H: string;
begin
  { the first of the wanted fonts that is installed, with the name that Tk
    gives it }
  Have := W.Tk.SplitStrings(W.Tk.Call(['font', 'families']));
  for Want in Wanted do
    for H in Have do
      if SameText(H, Want) then
        Exit(H);
  { otherwise the font that Tk has already }
  Result := W.Tk.Call(['font', 'actual', 'TkDefaultFont',
    '-family']).AsStr;
end;

procedure SetFonts(Tk: TTkApp; S: Integer; const Family: string);
const
  Plain: array[0..4] of string = ('TkDefaultFont', 'TkTextFont',
    'TkTooltipFont', 'TkSmallCaptionFont', 'TkIconFont');
  Strong: array[0..2] of string = ('TkMenuFont', 'TkHeadingFont',
    'TkCaptionFont');
var
  F: string;
begin
  { a size below 0 is in pixels }
  for F in Plain do
    Tk.Call(['font', 'configure', F, '-family', Family, '-size', -13 * S,
      '-weight', 'normal']);
  for F in Strong do
    Tk.Call(['font', 'configure', F, '-family', Family, '-size', -13 * S,
      '-weight', 'bold']);
  { the font for programs keeps its family }
  Tk.Call(['font', 'configure', 'TkFixedFont', '-size', -13 * S]);
end;

procedure SetOptions(Root: TMisc; S: Integer);

  procedure Put(const Pattern: string; const Value: TTkValue);
  begin
    { the lowest rank, so that the program and the user can overrule it }
    Root.OptionAdd(Pattern, Value, 'widgetDefault');
  end;

const
  Lined: array[0..5] of string = ('Button', 'Entry', 'Listbox', 'Menu',
    'Spinbox', 'Text');
  Quiet: array[0..11] of string = ('Button', 'Canvas', 'Checkbutton',
    'Entry', 'Frame', 'Label', 'Listbox', 'Menubutton', 'Radiobutton',
    'Scale', 'Scrollbar', 'Text');
var
  C: string;
begin
  { black on white, and white on black for what is active or selected }
  Put('*background', 'white');
  Put('*foreground', 'black');
  Put('*activeBackground', 'black');
  Put('*activeForeground', 'white');
  Put('*disabledForeground', OffColor);
  Put('*selectBackground', 'black');
  Put('*selectForeground', 'white');
  Put('*inactiveSelectBackground', OffColor);
  Put('*insertBackground', 'black');
  Put('*insertWidth', S);
  Put('*highlightBackground', 'white');
  Put('*highlightColor', 'black');
  Put('*selectBorderWidth', 0);
  Put('*troughColor', '#c0c0c0');
  { these get a black line around them }
  for C in Lined do
  begin
    Put('*' + C + '.relief', 'solid');
    Put('*' + C + '.borderWidth', S);
  end;
  { no second ring for the keyboard focus }
  for C in Quiet do
    Put('*' + C + '.highlightThickness', 0);
  Put('*Button.padX', 12 * S);
  Put('*Button.padY', 2 * S);
  Put('*Checkbutton.selectColor', 'white');
  Put('*Radiobutton.selectColor', 'white');
  Put('*Menu.selectColor', 'black');
  Put('*Menu.activeBorderWidth', 2 * S);
  Put('*Menu.tearOff', 0);
  Put('*Menubutton.padX', 10 * S);
  Put('*Menubutton.padY', 3 * S);
  Put('*Scrollbar.relief', 'solid');
  Put('*Scrollbar.borderWidth', S);
  Put('*Scrollbar.elementBorderWidth', S);
  Put('*Scrollbar.width', 14 * S);
  { the list of a combobox is a classic widget and does not follow the theme }
  Put('*TCombobox*Listbox.font', 'TkTextFont');
end;

procedure MakeElements(Root: TMisc; St: TStyle; S: Integer);
var
  Tk: TTkApp;
  Empty: string;

  procedure Element(const Name: string; const Images,
    Options: array of TTkValue);
  begin
    St.ElementCreate(Name, 'image', Images, Options);
  end;

  procedure Arrow(const Name: string; Side: Char; Boxed: Boolean);
  var
    Up, Down, Off: string;
  begin
    Up := DrawArrow(Tk, S, Name, Side, False, False, Boxed);
    Down := DrawArrow(Tk, S, Name + '.down', Side, True, False, Boxed);
    Off := DrawArrow(Tk, S, Name + '.off', Side, False, True, Boxed);
    Element(Name, [Up, TkTuple(['background', Off]),
      { the first image is the normal one, then states with their images; the
        first that fits is used }
      TkTuple(['disabled', Off]), TkTuple(['pressed', Down])], []);
  end;

  procedure Field(const Name: string);
  begin
    { a thicker line shows the field with the focus }
    Element(Name, [DrawBox(Tk, S, 'field', 8, 1, flWhite),
      TkTuple(['disabled', DrawBox(Tk, S, 'field.off', 8, 1, flGray)]),
      TkTuple(['focus', DrawBox(Tk, S, 'field.focus', 8, 2, flWhite)])],
      ['border', 3 * S, 'padding', TkTuple([4 * S, 3 * S]), 'sticky',
      'nswe']);
  end;

begin
  Tk := Root.Tk;
  { the more exact states come first, for the first that fits wins }
  Element('Button.border', [
    DrawButton(Tk, S, 'button', False, False),
    TkTuple(['pressed', '!disabled', 'alternate',
      DrawButton(Tk, S, 'button.ringdown', True, True)]),
    TkTuple(['pressed', '!disabled',
      DrawButton(Tk, S, 'button.down', False, True)]),
    TkTuple(['alternate', DrawButton(Tk, S, 'button.ring', True, False)])],
    { the border does not stretch, only the middle does }
    ['border', 13 * S, 'padding', TkTuple([12 * S, 5 * S]), 'sticky',
    'nswe']);
  Element('Toolbutton.border', [DrawBox(Tk, S, 'tool', 8, 0, flWhite),
    TkTuple(['pressed', DrawBox(Tk, S, 'tool.down', 8, 1, flBlack)]),
    { the picture was drawn in the line above }
    TkTuple(['selected', ImageName(S, 'tool.down')]),
    TkTuple(['active', DrawBox(Tk, S, 'tool.over', 8, 1, flWhite)])],
    ['border', 2 * S, 'padding', TkTuple([5 * S, 3 * S]), 'sticky',
    'nswe']);

  Element('Checkbutton.indicator', [
    DrawCheck(Tk, S, 'check', 2, 0, False, False),
    TkTuple(['disabled', 'selected',
      DrawCheck(Tk, S, 'check.onoff', 2, 1, False, True)]),
    TkTuple(['disabled', DrawCheck(Tk, S, 'check.off', 2, 0, False, True)]),
    TkTuple(['alternate', DrawCheck(Tk, S, 'check.tri', 2, 2, False,
      False)]),
    TkTuple(['pressed', 'selected',
      DrawCheck(Tk, S, 'check.ondown', 2, 1, True, False)]),
    TkTuple(['pressed', DrawCheck(Tk, S, 'check.down', 2, 0, True,
      False)]),
    TkTuple(['selected', DrawCheck(Tk, S, 'check.on', 2, 1, False,
      False)])], ['sticky', 'w']);
  Element('Radiobutton.indicator', [
    DrawCheck(Tk, S, 'radio', CheckSize / 2, 0, False, False),
    TkTuple(['disabled', 'selected',
      DrawCheck(Tk, S, 'radio.onoff', CheckSize / 2, 1, False, True)]),
    TkTuple(['disabled',
      DrawCheck(Tk, S, 'radio.off', CheckSize / 2, 0, False, True)]),
    TkTuple(['alternate',
      DrawCheck(Tk, S, 'radio.tri', CheckSize / 2, 2, False, False)]),
    TkTuple(['pressed', 'selected',
      DrawCheck(Tk, S, 'radio.ondown', CheckSize / 2, 1, True, False)]),
    { pressed without selected }
    TkTuple(['pressed',
      DrawCheck(Tk, S, 'radio.down', CheckSize / 2, 0, True, False)]),
    TkTuple(['selected',
      { a radio button is a check box with a radius of half its size }
      DrawCheck(Tk, S, 'radio.on', CheckSize / 2, 1, False, False)])],
    ['sticky', 'w']);

  { The state background is that of the scroll bars of a window that is not
    active: white, without arrows and elevator. }
  Empty := DrawBox(Tk, S, 'trough.empty', BarSize, 1, flWhite);
  Element('Scrollbar.trough', [
    DrawBox(Tk, S, 'trough', BarSize, 1, flDither),
    TkTuple(['background', Empty])],
    ['border', 1 * S, 'padding', 0, 'sticky', 'nswe']);
  Element('Scrollbar.thumb', [DrawBox(Tk, S, 'thumb', BarSize, 1, flWhite),
    TkTuple(['background', Empty]),
    TkTuple(['disabled', ImageName(S, 'trough')]),
    TkTuple(['pressed', DrawBox(Tk, S, 'thumb.down', BarSize, 2,
      flWhite)])],
    ['border', 2 * S, 'sticky', 'nswe']);
  Arrow('Vertical.Scrollbar.uparrow', 'u', True);
  Arrow('Vertical.Scrollbar.downarrow', 'd', True);
  Arrow('Horizontal.Scrollbar.leftarrow', 'l', True);
  Arrow('Horizontal.Scrollbar.rightarrow', 'r', True);

  Field('Entry.field');
  Field('Combobox.field');
  Field('Spinbox.field');
  Arrow('Combobox.downarrow', 'd', False);

  Element('Spinbox.uparrow', [DrawMark(Tk, S, 'mark.up', True, 1),
    TkTuple(['disabled', DrawMark(Tk, S, 'mark.upoff', True, 0.45)])],
    ['sticky', '']);
  Element('Spinbox.downarrow', [DrawMark(Tk, S, 'mark', False, 1),
    TkTuple(['disabled', DrawMark(Tk, S, 'mark.off', False, 0.45)])],
    ['sticky', '']);
  { the same mark as in the spin box }
  Element('Menubutton.indicator', [ImageName(S, 'mark'),
    TkTuple(['disabled', ImageName(S, 'mark.off')])], ['sticky', '']);

  Element('Notebook.client', [DrawBox(Tk, S, 'client', 8, 1, flWhite)],
    ['border', 2 * S, 'padding', 2 * S, 'sticky', 'nswe']);
  Element('Notebook.tab', [DrawBox(Tk, S, 'tab', 8, 1, flWhite),
    TkTuple(['selected', DrawBox(Tk, S, 'tab.on', 8, 1, flBlack)])],
    ['border', 2 * S, 'padding', TkTuple([10 * S, 3 * S]), 'sticky',
    'nswe']);
  Element('Labelframe.border', [DrawBox(Tk, S, 'group', 8, 1, flWhite)],
    ['border', 2 * S, 'sticky', 'nswe']);
  Element('Treeheading.cell', [DrawHeading(Tk, S, 'heading', False),
    TkTuple(['pressed', DrawHeading(Tk, S, 'heading.down', True)])],
    ['border', 2 * S, 'padding', TkTuple([3 * S, 2 * S]), 'sticky',
    'nswe']);
  Element('Treeview.field', [DrawBox(Tk, S, 'tree', 8, 1, flWhite)],
    ['border', 2 * S, 'padding', 1 * S, 'sticky', 'nswe']);
  { user1 is the state open of a row, user2 that of a leaf }
  Element('Treeitem.indicator', [
    DrawTurner(Tk, S, 'turner', False, False, False),
    TkTuple(['user2', 'selected',
      DrawTurner(Tk, S, 'turner.leafon', False, True, True)]),
    TkTuple(['user2', DrawTurner(Tk, S, 'turner.leaf', False, True,
      False)]),
    TkTuple(['user1', 'selected',
      DrawTurner(Tk, S, 'turner.openon', True, False, True)]),
    TkTuple(['user1', DrawTurner(Tk, S, 'turner.open', True, False,
      False)]),
    TkTuple(['selected', DrawTurner(Tk, S, 'turner.on', False, False,
      True)])], ['sticky', 'w']);

  Element('Progressbar.trough', [DrawBox(Tk, S, 'progress', 8, 1,
    flWhite)], ['border', 1 * S, 'padding', 0, 'sticky', 'nswe']);
  Element('Progressbar.pbar', [DrawBox(Tk, S, 'progress.bar', 12, 1,
    flDither)], ['border', 1 * S, 'sticky', 'nswe']);
  Element('Horizontal.Scale.trough', [DrawGroove(Tk, S, 'groove.h',
    False)], ['border', TkTuple([2 * S, 0]), 'sticky', 'nswe']);
  Element('Vertical.Scale.trough', [DrawGroove(Tk, S, 'groove.v', True)],
    ['border', TkTuple([0, 2 * S]), 'sticky', 'nswe']);
  Element('Scale.slider', [DrawKnob(Tk, S, 'knob', flWhite),
    TkTuple(['disabled', DrawKnob(Tk, S, 'knob.off', flGray)]),
    TkTuple(['pressed', DrawKnob(Tk, S, 'knob.down', flBlack)])], []);
  Element('Separator.separator', [DrawBox(Tk, S, 'line', 1, 1, flBlack)],
    ['sticky', 'nswe']);
  Element('Sizegrip.sizegrip', [DrawGrow(Tk, S, 'grip', True, False)], []);
  { not elements: pictures for the windows of the desktop }
  DrawGrow(Tk, S, 'grow', True, True);
  DrawGrow(Tk, S, 'grow.off', False, True);
  DrawSheet(Tk, S, 'sheet', False);
  DrawSheet(Tk, S, 'sheet.on', True);
end;

procedure MakeStyles(St: TStyle; S: Integer);

  function States(const Pairs: array of string): TTkValue;
  var
    N: Integer;
    Parts: TStringArray;
    Words: TTkValueArray;
    All: TTkValueArray;
  begin
    All := nil;
    SetLength(All, Length(Pairs) div 2);
    for N := 0 to High(All) do
    begin
      { one or two states and a value for each pair }
      Parts := Pairs[2 * N].Split([' ']);
      Words := TkConcat(TkTuple([]).Items, [Pairs[2 * N + 1]]);
      if Length(Parts) = 2 then
        Words := TkArray([Parts[0], Parts[1], Pairs[2 * N + 1]])
      else
        Words := TkArray([Parts[0], Pairs[2 * N + 1]]);
      All[N] := TkTuple(Words);
    end;
    Result := TkTuple(All);
  end;

const
  Tools: array[0..1] of string = ('Toolbutton', 'TMenubutton');
var
  T: string;
begin
  { the settings for all widgets; the dot is the root of the styles }
  St.Configure('.', ['background', 'white', 'foreground', 'black',
    'troughcolor', 'white', 'selectbackground', 'black',
    'selectforeground', 'white', 'fieldbackground', 'white', 'insertcolor',
    'black', 'insertwidth', S, 'bordercolor', 'black', 'font',
    'TkDefaultFont', 'borderwidth', S]);
  St.Map('.', ['foreground', States(['disabled', OffColor]),
    'selectbackground', States(['!focus', '#b0b0b0']),
    'selectforeground', States(['!focus', 'black'])]);
  { a negative width is a least width, in characters }
  St.Configure('TButton', ['anchor', 'center', 'width', -8, 'shiftrelief',
    0]);
  St.Map('TButton', ['foreground', States(['disabled', OffColor,
    'pressed', 'white']), 'background', States(['pressed !disabled',
    'black'])]);
  for T in Tools do
    St.Map(T, ['foreground', States(['disabled', OffColor, 'pressed',
      'white', 'selected', 'white']), 'background', States(['pressed',
      'black', 'selected', 'black'])]);
  St.Layout('Toolbutton', TkTuple([TkTuple(['Toolbutton.border',
    TkDict(['sticky', 'nswe', 'children', TkTuple([
    TkTuple(['Toolbutton.label', TkDict(['sticky', 'nswe'])])])])])]));
  { no dashed ring around the text of a button }
  St.Layout('TButton', TkTuple([TkTuple(['Button.border',
    TkDict(['sticky', 'nswe', 'children', TkTuple([
    TkTuple(['Button.label', TkDict(['sticky', 'nswe'])])])])])]));
  { the same for the tabs: only the label, without a ring }
  St.Layout('TNotebook.Tab', TkTuple([TkTuple(['Notebook.tab',
    TkDict(['sticky', 'nswe', 'children', TkTuple([
    TkTuple(['Notebook.label', TkDict(['sticky', ''])])])])])]));
  { the tabs do not touch the edges }
  St.Configure('TNotebook', ['tabmargins', TkTuple([8 * S, 4 * S, 8 * S,
    0])]);
  St.Configure('TNotebook.Tab', ['font', 'TkHeadingFont']);
  St.Map('TNotebook.Tab', ['foreground', States(['disabled', OffColor,
    'selected', 'white']), 'background', States(['selected', 'black'])]);
  St.Configure('TLabelframe.Label', ['font', 'TkHeadingFont']);
  St.Configure('TLabelframe', ['padding', 6 * S]);
  St.Configure('Treeview', ['rowheight', 18 * S, 'indent', 14 * S]);
  St.Map('Treeview', ['background', States(['selected', 'black']),
    'foreground', States(['disabled', OffColor, 'selected', 'white'])]);
  { without an outline, for a table that fills a window }
  St.Layout('Plain.Treeview', TkTuple([TkTuple(['Treeview.padding',
    TkDict(['sticky', 'nswe', 'children', TkTuple([
    TkTuple(['Treeview.treearea', TkDict(['sticky', 'nswe'])])])])])]));
  St.Configure('Plain.Heading', ['font', 'TkHeadingFont']);
  St.Configure('Heading', ['font', 'TkHeadingFont']);
  St.Map('Heading', ['foreground', States(['pressed', 'white'])]);
  St.Configure('TMenubutton', ['padding', TkTuple([8 * S, 3 * S]),
    'relief', 'solid']);
  { without an outline and a mark, for a menu bar }
  St.Layout('Title.TMenubutton', TkTuple([TkTuple(['Menubutton.background',
    TkDict(['sticky', 'nswe'])]), TkTuple(['Menubutton.padding',
    TkDict(['sticky', 'nswe', 'children', TkTuple([
    TkTuple(['Menubutton.label', TkDict(['sticky', 'nswe'])])])])])]));
  St.Configure('Title.TMenubutton', ['padding', TkTuple([10 * S, 3 * S]),
    'font', 'TkMenuFont']);
  St.Configure('Horizontal.TProgressbar', ['thickness', 12 * S]);
  St.Configure('Vertical.TProgressbar', ['thickness', 12 * S]);
  { the bar between two panes }
  St.Configure('Sash', ['sashthickness', 6 * S, 'background', 'black']);
end;

procedure UseLisaLook(Root: TMisc; Scale: Integer);
var
  St: TStyle;
  Known: Boolean;
  Name, Theme: string;
begin
  if Scale < 1 then
    { 94 dots in an inch count as scale 1; without a wish it follows the
      screen }
    Scale := Max(1, Trunc(Root.WinfoFPixels('1i') / 94 + 0.5));
  { a theme for each scale }
  Theme := LISA_THEME + IntToStr(Scale);
  Root.SetVar(Prefix + 'scale', Scale);
  { the fonts are for the whole program }
  SetFonts(Root.Tk, Scale, LisaFontFamily(Root));
  SetOptions(Root, Scale);
  St := TStyle.Create(Root);
  try
    { a theme and its pictures are made only once }
    Known := False;
    for Name in St.ThemeNames do
      Known := Known or (Name = Theme);
    { the default theme gives what is not set here }
    if not Known then
      St.ThemeCreate(Theme, 'default', TkDict([]));
    St.ThemeUse(Theme);
    if not Known then
      MakeElements(Root, St, Scale);
    MakeStyles(St, Scale);
    { widgets that are there already draw themselves anew }
    Root.EventGenerate('<<ThemeChanged>>');
  finally
    St.Free;
  end;
  if Root.WinfoToplevel <> nil then
    { the window behind the widgets }
    Root.WinfoToplevel.Configure(['background', 'white']);
end;

{ ---- TLisaDesktop ---- }

{ the scroll bars under W: white or as usual }
procedure MarkScrollbars(W: TMisc; Active: Boolean);
var
  N: Integer;
begin
  { the state background makes the bar white, see the elements of the scroll
    bar }
  if W is TkTtk.TScrollbar then
    if Active then
      TkTtk.TScrollbar(W).State(['!background'])
    else
      TkTtk.TScrollbar(W).State(['background']);
  { all widgets inside, at any depth }
  for N := 0 to W.Children.Count - 1 do
    MarkScrollbars(TMisc(W.Children.Objects[N]), Active);
end;

constructor TLisaDesktop.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TLisaDesktop.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
var
  S: Integer;
begin
  inherited Create(AMaster, Pairs);
  FWindows := TFPList.Create;
  S := LisaScale(Self);
  { the look was not chosen yet: take it with the scale of the screen }
  if S = 0 then
  begin
    UseLisaLook(Root);
    S := LisaScale(Self);
  end;
  FMenuBar := Tkinter.TFrame.Create(Self, ['background', 'white']);
  FMenuBar.Pack(['side', 'top', 'fill', 'x']);
  { the black line under the menu bar }
  Tkinter.TFrame.Create(Self, ['background', 'black', 'height', S]).Pack(
    ['side', 'top', 'fill', 'x']);
  { the pattern of the desktop, larger when the size is known }
  FPattern := TPhotoImage.Create(Self, ['width', 2, 'height', 2]);
  FSurface := Tkinter.TLabel.Create(Self, ['image', FPattern,
    'borderwidth', 0, 'padx', 0, 'pady', 0, 'anchor', 'nw', 'width',
    640 * S, 'height', 400 * S]);
  { the windows are placed on this label }
  FSurface.Pack(['side', 'top', 'fill', 'both', 'expand', True]);
  FSurface.Bind('<Configure>', @SurfaceSized);
  { each click in the program is seen, to bring its window to the front }
  FPressedId := BindAll('<ButtonPress-1>', @Pressed, True);
  { and each scroll bar that appears }
  FMappedId := BindClass('TScrollbar', '<Map>', @ScrollbarMapped, True);
end;

destructor TLisaDesktop.Destroy;
begin
  inherited Destroy;
  FWindows.Free;
end;

procedure TLisaDesktop.CloseWindow;
begin
  { the handlers belong to the program and would outlive this widget }
  if Alive then
  begin
    { BindAll gives the handler to the root }
    TOpenMisc(TMisc(Root)).DoUnbind(['bind', 'all', '<ButtonPress-1>'],
      FPressedId);
    DoUnbind(['bind', 'TScrollbar', '<Map>'], FMappedId);
  end;
  inherited CloseWindow;
end;

procedure TLisaDesktop.SurfaceSized(Event: TTkEvent);
var
  S, W, H: Integer;
begin
  { The image only grows. Tk repeats the first tile over the rest. }
  S := LisaScale(Self);
  W := FTk.GetInt(FPattern['width']);
  H := FTk.GetInt(FPattern['height']);
  { large enough already }
  if (Event.Width <= W) and (Event.Height <= H) then
    Exit;
  { each side only grows }
  W := Max(W, Event.Width);
  H := Max(H, Event.Height);
  FPattern.Configure(['width', W, 'height', H]);
  { one tile of the chessboard: white, with two black squares }
  FTk.Call([FPattern, 'put', '#ffffff', '-to', 0, 0, 2 * S, 2 * S]);
  FTk.Call([FPattern, 'put', '#000000', '-to', 0, 0, S, S]);
  FTk.Call([FPattern, 'put', '#000000', '-to', S, S, 2 * S, 2 * S]);
  { and copies of it over the whole picture }
  FTk.Call([FPattern, 'copy', FPattern, '-from', 0, 0, 2 * S, 2 * S, '-to',
    0, 0, W, H]);
end;

{ the window of this desktop that W is in, or nil }
function TLisaDesktop.WindowOf(W: TMisc): TLisaWindow;
begin
  while W <> nil do
  begin
    { a window of another desktop does not count }
    if (W is TLisaWindow) and (TLisaWindow(W).FDesktop = Self) then
      Exit(TLisaWindow(W));
    W := W.Master;
  end;
  Result := nil;
end;

procedure TLisaDesktop.Pressed(Event: TTkEvent);
var
  W: TLisaWindow;
begin
  W := WindowOf(Event.Widget);
  { the click itself goes on to the widget }
  if (W <> nil) and (W <> FActive) then
    W.Activate;
end;

procedure TLisaDesktop.ScrollbarMapped(Event: TTkEvent);
var
  W: TLisaWindow;
begin
  { a scroll bar that was made while its window was not active }
  W := WindowOf(Event.Widget);
  if W <> nil then
    { white, if its window is not in front }
    MarkScrollbars(Event.Widget, W = FActive);
end;

procedure TLisaDesktop.SetActive(Window: TLisaWindow);
begin
  if Window = FActive then
    Exit;
  { the old one first, so that two are never black at the same time }
  if FActive <> nil then
    FActive.ShowActive(False);
  FActive := Window;
  if Window <> nil then
    Window.ShowActive(True);
end;

{ opens the menu of a themed title, which is black until the menu closes }
procedure TLisaDesktop.TitlePressed(Event: TTkEvent);
var
  B: TkTtk.TMenubutton;
begin
  B := TkTtk.TMenubutton(Event.Widget);
  B.State(['pressed']);
  { draw the black title before the menu opens }
  B.UpdateIdleTasks;
  { on macOS this returns when the menu has closed }
  { right under the title }
  FTk.Call(['tk_popup', B['menu'], B.WinfoRootX,
    B.WinfoRootY + B.WinfoHeight]);
  { the command of the menu may have closed the window }
  if B.WinfoExists then
    B.State(['!pressed']);
  { the usual reaction of the button would open the menu again }
  Event.Result := 'break';
end;

function TLisaDesktop.AddMenu(const Title: string): TMenu;
var
  B: TWidget;
begin
  { macOS draws a classic menu button itself, gray and with two arrows }
  if WindowingSystem = 'aqua' then
  begin
    B := TkTtk.TMenubutton.Create(FMenuBar, ['text', Title, 'style',
      'Title.TMenubutton']);
    B.Bind('<ButtonPress-1>', @TitlePressed);
  end
  else
    B := Tkinter.TMenubutton.Create(FMenuBar, ['text', Title, 'font',
      'TkMenuFont']);
  B.Pack(['side', 'left']);
  Result := TMenu.Create(B, ['font', 'TkMenuFont']);
  { the button knows its menu }
  B.Configure(['menu', Result]);
end;

{ ---- TLisaWindow ---- }

constructor TLisaWindow.Create(ADesktop: TLisaDesktop; const ATitle: string;
  X, Y, AWidth, AHeight: Integer);
var
  S: Integer;
begin
  S := LisaScale(ADesktop);
  { the black background is the outline of the window, seen at the edges }
  inherited Create(ADesktop.Surface, ['background', 'black',
    'borderwidth', 0]);
  FDesktop := ADesktop;
  FTitleBar := Tkinter.TLabel.Create(Self, ['text', ATitle, 'font',
    'TkCaptionFont', 'borderwidth', 0, 'pady', 2 * S]);
  FTitleBar.Pack(['side', 'top', 'fill', 'x', 'padx', S, 'pady',
    TkTuple([S, 0])]);
  { the icon lies on the title bar, at the left }
  FIcon := Tkinter.TLabel.Create(FTitleBar, ['borderwidth', 0, 'padx', 0,
    'pady', 0]);
  FIcon.Place(['relx', 0, 'x', 4 * S, 'rely', 0.5, 'anchor', 'w']);
  FBody := Tkinter.TFrame.Create(Self);
  { one line of the background stays free on all sides }
  FBody.Pack(['side', 'top', 'fill', 'both', 'expand', True, 'padx', S,
    'pady', S]);
  { the smallest size when it is changed with the mouse }
  FMinWidth := 120 * S;
  FMinHeight := 60 * S;
  FTitleBar.Bind('<ButtonPress-1>', @MovePressed);
  FTitleBar.Bind('<B1-Motion>', @Moved);
  FIcon.Bind('<Double-Button-1>', @IconOpened);
  { no place given }
  if X < 0 then
  begin
    { each new window a little lower }
    { after eight windows it starts again at the top }
    X := 24 + 22 * (ADesktop.FCascade mod 8);
    Y := 20 + 22 * (ADesktop.FCascade mod 8);
    Inc(ADesktop.FCascade);
  end;
  { places are given in lines of the Lisa }
  Place(['x', X * S, 'y', Max(Y, 0) * S]);
  if AWidth > 0 then
    PlaceConfigure(['width', AWidth * S]);
  if AHeight > 0 then
    PlaceConfigure(['height', AHeight * S]);
  ADesktop.FWindows.Add(Self);
  { a new window is in front }
  Activate;
end;

procedure TLisaWindow.CloseWindow;
var
  List: TFPList;
begin
  if not Alive then
    Exit;
  List := FDesktop.FWindows;
  { the desktop forgets it before it is gone }
  List.Remove(Self);
  if FDesktop.FActive = Self then
    FDesktop.FActive := nil;
  inherited CloseWindow;
  { the one below comes next }
  if FDesktop.Alive and FDesktop.Surface.Alive and
    (FDesktop.FActive = nil) and (List.Count > 0) then
    TLisaWindow(List.Last).Activate;
end;

procedure TLisaWindow.Activate;
begin
  { the end of the list is the front }
  FDesktop.FWindows.Remove(Self);
  FDesktop.FWindows.Add(Self);
  Lift;
  FDesktop.Active := Self;
end;

procedure TLisaWindow.Close;
begin
  if FOnClose <> nil then
    { the program decides, perhaps after a question }
    FOnClose()
  else
    DestroyWidget;
end;

procedure TLisaWindow.ShowActive(Active: Boolean);
begin
  if Active then
  begin
    { white on black shows the active window }
    FTitleBar.Configure(['background', 'black', 'foreground', 'white']);
    FIcon.Configure(['image', ImageName(LisaScale(Self), 'sheet.on'), 'background', 'black']);
  end
  else
  begin
    FTitleBar.Configure(['background', 'white', 'foreground', 'black']);
    FIcon.Configure(['image', ImageName(LisaScale(Self), 'sheet'), 'background', 'white']);
  end;
  if FGrowBox <> nil then
    if Active then
      FGrowBox['image'] := ImageName(LisaScale(Self), 'grow')
    else
      FGrowBox['image'] := ImageName(LisaScale(Self), 'grow.off');
  MarkScrollbars(FBody, Active);
end;

function TLisaWindow.GetTitle: string;
begin
  Result := FTitleBar['text'].AsStr;
end;

procedure TLisaWindow.SetTitle(const S: string);
begin
  FTitleBar['text'] := S;
end;

procedure TLisaWindow.MovePressed(Event: TTkEvent);
begin
  { where in the window the mouse button went down }
  FGrabX := Event.XRoot - WinfoX;
  FGrabY := Event.YRoot - WinfoY;
end;

procedure TLisaWindow.Moved(Event: TTkEvent);
var
  X, Y, Reach: Integer;
begin
  { a part of the title bar always stays on the desktop }
  Reach := 40 * LisaScale(Self);
  { the left edge may leave the desktop, but 40 lines stay visible }
  X := EnsureRange(Event.XRoot - FGrabX, Reach - WinfoWidth,
    Max(FDesktop.Surface.WinfoWidth - Reach, 0));
  { never above the upper edge, or the title bar could not be reached }
  Y := EnsureRange(Event.YRoot - FGrabY, 0,
    Max(FDesktop.Surface.WinfoHeight - Reach div 2, 0));
  PlaceConfigure(['x', X, 'y', Y]);
end;

procedure TLisaWindow.AddGrowBox;
var
  S: Integer;
begin
  { only one }
  if FGrowBox <> nil then
    Exit;
  S := LisaScale(Self);
  FGrowBox := Tkinter.TLabel.Create(Self, ['image', ImageName(LisaScale(Self), 'grow'),
    'borderwidth', 0, 'padx', 0, 'pady', 0]);
  { on the outline of the window }
  FGrowBox.Place(['relx', 1, 'rely', 1, 'width', BarSize * S, 'height',
    BarSize * S, 'anchor', 'se']);
  FGrowBox.Bind('<ButtonPress-1>', @GrowPressed);
  FGrowBox.Bind('<B1-Motion>', @Grown);
  { the picture that fits the state }
  ShowActive(FDesktop.Active = Self);
end;

procedure TLisaWindow.GrowPressed(Event: TTkEvent);
begin
  { the distance from the corner stays the same while pulling }
  FGrabX := Event.XRoot - WinfoWidth;
  FGrabY := Event.YRoot - WinfoHeight;
end;

procedure TLisaWindow.Grown(Event: TTkEvent);
begin
  PlaceConfigure(['width', Max(Event.XRoot - FGrabX, FMinWidth), 'height',
    Max(Event.YRoot - FGrabY, FMinHeight)]);
end;

procedure TLisaWindow.IconOpened(Event: TTkEvent);
begin
  { a double click on the icon closes the window, as on the Lisa }
  Close;
end;

end.
