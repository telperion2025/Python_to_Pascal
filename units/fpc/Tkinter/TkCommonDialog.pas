unit TkCommonDialog;

{ TkCommonDialog - Free Pascal port of Python's tkinter.commondialog: the
  base of the dialogs that Tk or the system draws.

  Translated from CPython 3.12, Lib/tkinter/commondialog.py.

  Adaptations: the class attribute command is the virtual method Command.
  _fixoptions, _fixresult and _test_callback are virtual methods too. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Tkinter;

type
  { tkinter.commondialog.Dialog }
  TCommonDialog = class
  private
    FMaster: TMisc;
  protected
    { the options, a dict }
    FOptions: TTkValue;
    { the Tk command }
    function Command: string; virtual; abstract;
    procedure FixOptions; virtual;
    function FixResult(Widget: TMisc;
      const Value: TTkValue): TTkValue; virtual;
    procedure TestCallback(AMaster: TMisc); virtual;
  public
    { AMaster nil: the option parent }
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    constructor Create(const Pairs: array of TTkValue);
    function Show: TTkValue;
    { with these options from now on }
    function Show(const Pairs: array of TTkValue): TTkValue;
    property Master: TMisc read FMaster;
    property Options: TTkValue read FOptions;
  end;

implementation

type
  { opens the protected methods of TMisc }
  TOpenMisc = class(TMisc);

constructor TCommonDialog.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  inherited Create;
  FOptions := TkCnfMerge(Pairs);
  { the parent among the options can take the place of the master }
  if (AMaster = nil) and FOptions.HasKey('parent') and
    (FOptions['parent'].Kind = tvObject) then
    AMaster := FOptions['parent'].O as TMisc;
  FMaster := AMaster;
end;

constructor TCommonDialog.Create(const Pairs: array of TTkValue);
begin
  Create(nil, Pairs);
end;

{ descendants change the options here before the dialog }
procedure TCommonDialog.FixOptions;
begin
  { hook }
end;

{ descendants change the result here }
function TCommonDialog.FixResult(Widget: TMisc;
  const Value: TTkValue): TTkValue;
begin
  { hook }
  Result := Value;
end;

{ for tests, which must press the buttons themselves }
procedure TCommonDialog.TestCallback(AMaster: TMisc);
begin
  { hook }
end;

function TCommonDialog.Show: TTkValue;
begin
  Result := Show([]);
end;

function TCommonDialog.Show(const Pairs: array of TTkValue): TTkValue;
var
  More: TTkValue;
  N: Integer;
  Widget: TMisc;
begin
  { update instance options }
  More := TkCnfMerge(Pairs);
  for N := 0 to More.Count - 1 do
    FOptions.Put(More.KeyAt(N), More.ValueAt(N));
  FixOptions;
  Widget := FMaster;
  { without a window, make one for the time of the dialog }
  if Widget = nil then
    Widget := GetTempRoot;
  try
    TestCallback(Widget);
    { the command waits until the user has closed the dialog }
    Result := Widget.Tk.CallArray(TkConcat([Command],
      TOpenMisc(Widget).OptionsOf(FOptions)));
    Result := FixResult(Widget, Result);
  finally
    { get rid of temporary widget }
    DestroyTempRoot(Widget);
  end;
end;

end.
