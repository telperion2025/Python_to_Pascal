unit TkDialog;

{ TkDialog - Free Pascal port of Python's tkinter.dialog: Tk's classic
  dialog with a bitmap, a text and any buttons.

  Translated from CPython 3.12, Lib/tkinter/dialog.py.

  The class is TTkDialog, as the unit TkSimpleDialog has a TDialog. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Tkinter;

const
  DIALOG_ICON = 'questhead';

type
  { tkinter.dialog.Dialog. Pairs: title, text, bitmap, default (a number)
    and strings (a tuple of the button texts); all of them are needed. }
  TTkDialog = class(TWidget)
  private
    FNum: Integer;
  public
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    procedure DestroyWidget; override;
    { the number of the button that was pressed }
    property Num: Integer read FNum;
  end;

implementation

type
  { opens the protected methods of TMisc }
  TOpenMisc = class(TMisc);

constructor TTkDialog.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
begin
  { the Tcl command makes the widget, so no Create here }
  CreateBare;
  Cnf := TkCnfMerge(Pairs);
  Setup(AMaster, Cnf);
  { gives the number of the button that was pressed }
  FNum := FTk.GetInt(FTk.CallArray(TkConcat(['tk_dialog', FW,
    Cnf['title'], Cnf['text'], Cnf['bitmap'], Cnf['default']],
    Cnf['strings'].Items)));
  try
    { most often it has gone already }
    FTk.Call(['destroy', FW]);
  except
    on ETclError do
      ;
  end;
  TOpenMisc(Master).ForgetChild(Self);
end;

procedure TTkDialog.DestroyWidget;
begin
  { the window is gone already }
end;

end.
