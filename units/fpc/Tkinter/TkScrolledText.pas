unit TkScrolledText;

{ TkScrolledText - Free Pascal port of Python's tkinter.scrolledtext: a text
  widget with a scroll bar.

  Translated from CPython 3.12, Lib/tkinter/scrolledtext.py.

  The text is in a frame with the scroll bar. Pack, Grid and Place work on
  that frame, as in Python, by the virtual method LayoutName; so they do it
  for a variable of the type TText or TWidget too. The text belongs to the
  frame. DestroyWidget closes the text only, as in Python;
  Frame.DestroyWidget closes both. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Tkinter;

type
  { tkinter.scrolledtext.ScrolledText }
  TScrolledText = class(TText)
  private
    FFrame: TFrame;
    FVBar: TScrollbar;
    FReady: Boolean;
  protected
    function LayoutName: string; override;
  public
    constructor Create(AMaster: TMisc = nil);
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    { __str__: the frame }
    function TclName: string; override;
    property Frame: TFrame read FFrame;
    property VBar: TScrollbar read FVBar;
  end;

implementation

constructor TScrolledText.Create(AMaster: TMisc);
begin
  Create(AMaster, []);
end;

constructor TScrolledText.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
begin
  { the frame holds the text and its scroll bar }
  FFrame := TFrame.Create(AMaster);
  FVBar := TScrollbar.Create(FFrame);
  FVBar.Pack(['side', 'right', 'fill', 'y']);
  Cnf := TkCnfMerge(Pairs);
  { the text tells the bar which part is shown }
  Cnf.Put('yscrollcommand', @FVBar.SetArgs);
  inherited Create(FFrame, [Cnf]);
  Pack(['side', 'left', 'fill', 'both', 'expand', True]);
  { the bar tells the text where to go }
  FVBar['command'] := @YViewArgs;
  { from now on the geometry methods are those of the frame }
  FReady := True;
end;

function TScrolledText.LayoutName: string;
begin
  { while the text itself is packed, it must be placed and not the frame }
  if FReady then
    Result := FFrame.TclName
  else
    Result := inherited LayoutName;
end;

function TScrolledText.TclName: string;
begin
  { other widgets see the frame only }
  Result := FFrame.TclName;
end;

end.
