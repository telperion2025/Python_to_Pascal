unit TkColorChooser;

{ TkColorChooser - Free Pascal port of Python's tkinter.colorchooser.

  Translated from CPython 3.12, Lib/tkinter/colorchooser.py.

  AskColor returns a tuple as Python does: a tuple of red, green and blue
  from 0 to 255, and the name of the color ('#ff8000'); two times TkNone if
  the user cancels. PickColor is an addition for the usual case. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Tkinter, TkCommonDialog;

type
  { tkinter.colorchooser.Chooser: options initialcolor (a name or a tuple
    of red, green and blue), parent and title }
  TColorChooser = class(TCommonDialog)
  protected
    function Command: string; override;
    procedure FixOptions; override;
    function FixResult(Widget: TMisc;
      const Value: TTkValue): TTkValue; override;
  end;

{ Color: the color to begin with, or TkNone }
function AskColor(const Color: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
function AskColor: TTkValue;
{ False if the user cancels; else Color is the name of the chosen one }
function PickColor(var Color: string; Parent: TMisc = nil): Boolean;

implementation

uses
  SysUtils, PyTypes;

{ the Tcl command that shows the dialog }
function TColorChooser.Command: string;
begin
  Result := 'tk_chooseColor';
end;

procedure TColorChooser.FixOptions;
var
  Color: TTkValue;
begin
  if not FOptions.HasKey('initialcolor') then
    Exit;
  Color := FOptions['initialcolor'];
  if Color.Kind = tvTuple then
    { assume an RGB triplet }
    FOptions.Put('initialcolor', '#' + LowerCase(
      HexStr(Color[0].AsInt, 2) + HexStr(Color[1].AsInt, 2) +
      HexStr(Color[2].AsInt, 2)));
end;

{ gives the three parts from 0 to 255, and the colour as text }
function TColorChooser.FixResult(Widget: TMisc;
  const Value: TTkValue): TTkValue;
var
  C: TIntArray;
begin
  { The result can be many things: an empty tuple, an empty string or a
    Tcl object, so this treats each as it comes. }
  if Value.IsNone or ((Value.Kind = tvTuple) and (Value.Items = nil)) or
    (Value.AsStr = '') then
    Exit(TkTuple([TkNone, TkNone])); { canceled }
  { also names such as red are turned into numbers }
  C := Widget.WinfoRgb(Value.AsStr);
  Result := TkTuple([TkTuple([C[0] div 256, C[1] div 256, C[2] div 256]),
    Value.AsStr]);
end;

{ shows the dialog once }
function AskColor(const Color: TTkValue;
  const Pairs: array of TTkValue): TTkValue;
var
  Options: TTkValue;
  Chooser: TColorChooser;
begin
  Options := TkCnfMerge(Pairs);
  { no colour is given as None }
  if Color.AsBool then
    Options.Put('initialcolor', Color);
  Chooser := TColorChooser.Create([Options]);
  try
    Result := Chooser.Show;
  finally
    Chooser.Free;
  end;
end;

function AskColor: TTkValue;
begin
  Result := AskColor(TkNone, []);
end;

{ the simple form: True if a colour was chosen }
function PickColor(var Color: string; Parent: TMisc): Boolean;
var
  Res: TTkValue;
begin
  if Parent = nil then
    Res := AskColor(Color, [])
  else
    Res := AskColor(Color, ['parent', Parent]);
  Result := not Res[1].IsNone;
  if Result then
    Color := Res[1].AsStr;
end;

end.
