program test_LisaLook;

{ Tests of LisaLook. It is no port, so there is nothing of CPython to
  compare with; these tests look at the pictures, the theme and the windows.
  They need Tcl/Tk and a display, and test nothing without them. With
  TKINTER_TEST_REQUIRED=1 in the environment that is an error. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, PyTypes, TestKit, TclTk, Tkinter, TkTtk, LisaLook;

type
  TCloser = class
    Closed: Integer;
    procedure Close;
  end;

var
  Root: TTk;

procedure TCloser.Close;
begin
  Inc(Closed);
end;

function HaveWindows: Boolean;
begin
  if not TclTkAvailable then
    Exit(False);
  {$if defined(unix) and not defined(darwin)}
  if GetEnvironmentVariable('DISPLAY') = '' then
    Exit(False);
  {$endif}
  try
    Root := TTk.Create;
    Result := True;
  except
    on E: ETclError do
      Result := False;
  end;
end;

{ the color of a point of an image, as red green blue }
function Pixel(const Image: string; X, Y: Integer): string;
begin
  Result := TkStringify(Root.Tk.Call([Image, 'get', X, Y]));
end;

procedure TestPictures(Scale: Integer);
var
  Name: string;
  S: Integer;
begin
  S := Scale;
  Name := 'lisalook.' + IntToStr(S) + '.';
  CheckInt(28 * S, Root.Tk.GetInt(Root.Tk.Call(['image', 'width',
    Name + 'button'])), 'the size of a button grows with the scale');
  CheckStr('{255 255 255}', Pixel(Name + 'button', 0, 0),
    'the corner of a button');
  CheckStr('{255 255 255}', Pixel(Name + 'button', 14 * S, 14 * S),
    'the inside of a button');
  CheckStr('{0 0 0}', Pixel(Name + 'button', 14 * S, 3 * S),
    'the outline of a button');
  CheckStr('{0 0 0}', Pixel(Name + 'button', 14 * S, 4 * S - 1),
    'the outline is as thick as the scale');
  CheckStr('{255 255 255}', Pixel(Name + 'button', 14 * S, 4 * S),
    'and no thicker');
  CheckStr('{0 0 0}', Pixel(Name + 'button.down', 14 * S, 14 * S),
    'a pressed button is black');
  CheckStr('{0 0 0}', Pixel(Name + 'button.ring', 14 * S, 0),
    'the ring of the default button');
  CheckStr('{255 255 255}', Pixel(Name + 'trough', S, 2 * S),
    'the dither of a scroll bar: white');
  CheckStr('{0 0 0}', Pixel(Name + 'trough', S, S),
    'the dither of a scroll bar: black');
end;

procedure TestTheme;
var
  St: TStyle;
  B: TkTtk.TButton;
  M: TkTtk.TMenubutton;
  E: Tkinter.TEntry;
begin
  CheckInt(0, LisaScale(Root), 'no scale before');
  UseLisaLook(Root, 1);
  CheckInt(1, LisaScale(Root), 'the scale');
  St := TStyle.Create(Root);
  CheckStr('lisa1', St.ThemeUse, 'the theme');
  TestPictures(1);
  UseLisaLook(Root, 2);
  CheckStr('lisa2', St.ThemeUse, 'another scale is another theme');
  TestPictures(2);
  UseLisaLook(Root, 1);
  CheckStr('lisa1', St.ThemeUse, 'back again');
  UseLisaLook(Root);
  Check(LisaScale(Root) >= 1, 'the scale of the screen');
  UseLisaLook(Root, 1);
  CheckStr('white', St.Lookup('TButton', 'foreground', TkTuple(['pressed']),
    TkNone).AsStr, 'the text of a pressed button');
  Check(LisaFontFamily(Root) <> '', 'the font');
  CheckStr('white', Root['background'].AsStr, 'the window is white');
  E := Tkinter.TEntry.Create(Root);
  CheckStr('solid', E['relief'].AsStr, 'the classic widgets change too');
  CheckStr('black', E['selectbackground'].AsStr, 'the selection is black');
  B := TkTtk.TButton.Create(Root, ['text', 'OK', 'default', 'active']);
  B.Pack;
  Root.Update;
  Check(B.Instate(['alternate']), 'the state of the ring');
  Check(B.WinfoReqHeight >= 28, 'the height of a button');
  B.DestroyWidget;
  E.DestroyWidget;
  M := TkTtk.TMenubutton.Create(Root, ['text', 'Edit', 'style',
    'Title.TMenubutton']);
  M.Pack;
  Root.Update;
  CheckStr('label', M.Identify(M.WinfoWidth div 2,
    M.WinfoHeight div 2), 'the title of a menu');
  M.DestroyWidget;
end;

procedure TestDesktop;
var
  D: TLisaDesktop;
  A, B: TLisaWindow;
  C: TCloser;
  M: TMenu;
  Bar: TkTtk.TScrollbar;
  Title: TMisc;
  X: Integer;
begin
  D := TLisaDesktop.Create(Root);
  D.Pack(['fill', 'both', 'expand', True]);
  Root.Geometry('640x400+0+0');
  M := D.AddMenu('File/Print');
  M.AddCommand(['label', 'Quit']);
  CheckInt(0, M.Index('end'), 'a menu');
  A := TLisaWindow.Create(D, 'One', 20, 30, 200, 120);
  A.AddGrowBox;
  B := TLisaWindow.Create(D, 'Two', 60, 60, 200, 120);
  { made while its window is behind }
  Bar := TkTtk.TScrollbar.Create(A.Body);
  Bar.Pack(['side', 'right', 'fill', 'y']);
  Root.Update;
  CheckInt(20, A.WinfoX, 'the place of a window');
  CheckInt(200, A.WinfoWidth, 'the width of a window');
  CheckStr('One', A.Title, 'the title');
  B.Title := 'Three';
  CheckStr('Three', B.Title, 'another title');
  Check(D.Active = B, 'the last window is active');
  Check(Bar.Instate(['background']), 'scroll bars behind are white');
  A.Activate;
  Check(D.Active = A, 'Activate');
  Check(not Bar.Instate(['background']), 'its scroll bars are not');
  { a click in a window makes it active }
  B.Body.EventGenerate('<ButtonPress-1>', ['x', 5, 'y', 5]);
  Check(D.Active = B, 'a click makes a window active');
  { moving by the title bar }
  Title := TMisc(B.Children.Objects[0]);
  X := B.WinfoX;
  Title.EventGenerate('<ButtonPress-1>', ['x', 50, 'y', 5, 'rootx', 100,
    'rooty', 100]);
  Title.EventGenerate('<B1-Motion>', ['x', 60, 'y', 5, 'rootx', 110,
    'rooty', 107]);
  Root.Update;
  CheckInt(X + 10, B.WinfoX, 'a window moves with its title bar');
  C := TCloser.Create;
  B.OnClose := @C.Close;
  B.Close;
  CheckInt(1, C.Closed, 'OnClose');
  Check(B.Alive, 'OnClose decides');
  B.OnClose := nil;
  B.Close;
  Check(not B.Alive, 'Close');
  Check(D.Active = A, 'the window below becomes active');
  A.DestroyWidget;
  Check(D.Active = nil, 'no window is left');
  D.Free;
  { nothing of the desktop is called after that }
  Root.EventGenerate('<ButtonPress-1>', ['x', 5, 'y', 5]);
  CheckStr('', Root.Tk.Eval('string trim [bind TScrollbar <Map>]'),
    'the handlers of a desktop go with it');
  C.Free;
end;

begin
  Root := nil;
  if HaveWindows then
  begin
    TestTheme;
    TestDesktop;
    Root.Free;
  end
  else
  begin
    WriteLn('No windows tested: Tcl/Tk or a display is missing.');
    Check(GetEnvironmentVariable('TKINTER_TEST_REQUIRED') <> '1',
      'windows can be tested');
  end;
  Halt(TestFinish);
end.
